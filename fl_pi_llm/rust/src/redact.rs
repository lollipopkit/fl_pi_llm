//! Outbound redaction: secrets in what is sent to a model, replaced by
//! placeholders that are put back in the answer.
//!
//! A conversation carries whatever the machine it is about printed — a
//! command's output, a config file, an environment dump — and some of that is
//! a live credential. The model endpoint is somebody else's, so the rule is
//! the one a log would follow: a secret does not leave the device.
//!
//! **Only what a pattern can recognise.** A rule that guessed at host names or
//! bare words would rewrite the conversation into something the model cannot
//! answer about, and a false positive costs a wrong answer while a false
//! negative costs a credential. So the rules below match shapes that are their
//! own evidence: a private-key block, a token with a vendor's fixed prefix, a
//! JWT's three-part header, a URL that carries a password, a bearer token, a
//! `key=value` whose key names a credential.
//!
//! **Placeholders are reversible within their session.** Each distinct secret
//! keeps one placeholder for as long as the conversation does, so the model
//! can refer to it, and the answer has the real value put back before anyone
//! reads it.
//!
//! Compiled with `regex`'s automata and nothing else: a custom rule is a
//! pattern a person typed, and the one engine here answers in time linear in
//! its input whatever that pattern is.

use std::collections::HashMap;

use regex::Regex;
use serde::{Deserialize, Serialize};

/// A rule a person wrote, on top of the built-in ones.
///
/// `pattern` is a Rust `regex` — the same syntax the built-ins use. With no
/// `group` the whole match is what is replaced; with one, only that capture,
/// which is how a rule keeps the part of a line worth reading.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Rule {
    pub pattern: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub group: Option<usize>,
    /// What the rule is, in a log or a settings page.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub enabled: Option<bool>,
}

/// What to keep out of the conversation, and how it is put back.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    /// Off is the built-in rules too: a caller that turns this off sends
    /// everything, and gets no placeholders to restore.
    pub enabled: bool,
    /// Never touched, whatever else matches: a host name that keeps coming up
    /// is often the point of the conversation.
    pub allow: Vec<String>,
    /// Prefixes a host issues for a value it keeps itself — `sec_` and the
    /// like. Such a string is a handle the model is meant to hold, so it is
    /// never treated as a secret; hiding it would leave the host unable to
    /// trade it back.
    pub handles: Vec<String>,
    /// Built-in kinds switched off by name — the same names a placeholder
    /// carries, `github_token` and the like. Empty keeps every one.
    pub off: Vec<String>,
    pub custom: Vec<Rule>,
}

impl Settings {
    /// Every rule on, nothing allowed or treated as a handle, nothing added.
    pub fn conservative() -> Self {
        Self { enabled: true, allow: Vec::new(), handles: Vec::new(), off: Vec::new(), custom: Vec::new() }
    }
}

/// A built-in rule, as a settings page lists it: the kind its placeholders
/// are named after, and what it matches.
#[derive(Debug, Clone, Serialize)]
pub struct BuiltinRule {
    pub kind: &'static str,
    pub pattern: &'static str,
}

/// Every built-in rule, in the order they apply.
pub fn builtin_rules() -> Vec<BuiltinRule> {
    BUILTIN.iter().map(|b| BuiltinRule { kind: b.kind, pattern: b.pattern }).collect()
}

/// Why [settings] would be refused, naming every rule that does not compile.
pub fn check(settings: &Settings) -> Result<(), String> {
    let (_, errors) = compile(settings);
    if errors.is_empty() { Ok(()) } else { Err(errors.join("; ")) }
}

/// Every rule [settings] keeps on, and why each one left out does not compile.
fn compile(settings: &Settings) -> (Vec<(Compiled, String)>, Vec<String>) {
    let mut rules = Vec::new();
    let mut errors = Vec::new();
    for b in BUILTIN {
        if settings.off.iter().any(|o| o == b.kind) {
            continue;
        }
        match Compiled::new_with_group(b.pattern, b.group, b.filter_non_secrets) {
            Ok(c) => rules.push((c, b.kind.to_string())),
            Err(e) => errors.push(format!("built-in {}: {e}", b.kind)),
        }
    }
    for rule in settings.custom.iter().filter(|r| r.enabled.unwrap_or(true)) {
        let name = rule.name.clone().unwrap_or_else(|| "custom".into());
        match Compiled::new(&rule.pattern, rule.group) {
            Ok(c) => rules.push((c, name)),
            Err(e) => errors.push(format!("{}: {e}", rule.name.as_deref().unwrap_or(&rule.pattern))),
        }
    }
    (rules, errors)
}

/// What one rule matched, before it becomes a placeholder.
struct Hit {
    start: usize,
    end: usize,
    /// Which rule: the placeholder says what kind of secret was hidden, which
    /// is what a reader of the conversation or its log needs.
    kind: String,
}

/// One conversation's redaction: the rules compiled once, and the secrets it
/// has already hidden.
pub struct Redactor {
    rules: Vec<(Compiled, String)>,
    allow: Vec<String>,
    /// A value starting with one of these is a handle, not a secret.
    handles: Vec<String>,
    /// Off keeps everything else: what was hidden before is still put back,
    /// because a placeholder already handed out is the app's own secret.
    enabled: bool,
    /// Real value → placeholder, and back. Keyed by the value so the same
    /// secret keeps the same name across turns.
    hidden: HashMap<String, String>,
    restore: HashMap<String, String>,
    /// [restore]'s placeholders, longest first, so `_10_` is not eaten by
    /// `_1_`. Rebuilt when one is handed out, which is rare.
    ordered: Vec<String>,
    /// How many of each kind have been handed out.
    counts: HashMap<String, usize>,
    /// What was hidden since the last [take_report], by kind.
    hits: HashMap<String, usize>,
}

#[derive(Clone, Copy)]
enum CaptureGroup {
    Whole,
    One(usize),
    /// First participating capture group among the listed indices.
    FirstOf(&'static [usize]),
}

struct BuiltinDef {
    kind: &'static str,
    pattern: &'static str,
    group: CaptureGroup,
    filter_non_secrets: bool,
}

struct Compiled {
    re: Regex,
    group: CaptureGroup,
    /// Built-in heuristic `key=value` secret matcher: filters out obvious
    /// programming type annotations, code expressions, and placeholder words.
    filter_non_secrets: bool,
}

impl Compiled {
    fn new(pattern: &str, group: Option<usize>) -> Result<Self, String> {
        let capture = match group {
            None => CaptureGroup::Whole,
            Some(i) => CaptureGroup::One(i),
        };
        Self::new_with_group(pattern, capture, false)
    }

    fn new_with_group(
        pattern: &str,
        group: CaptureGroup,
        filter_non_secrets: bool,
    ) -> Result<Self, String> {
        let re = Regex::new(pattern).map_err(|e| e.to_string())?;
        // `captures_len` counts the whole match as group 0.
        match group {
            CaptureGroup::Whole => {}
            CaptureGroup::One(g) => {
                if g >= re.captures_len() {
                    return Err(format!("no group {g} in the pattern"));
                }
            }
            CaptureGroup::FirstOf(groups) => {
                for &g in groups {
                    if g >= re.captures_len() {
                        return Err(format!("no group {g} in the pattern"));
                    }
                }
            }
        }
        Ok(Self { re, group, filter_non_secrets })
    }

    /// The span this rule wants replaced: the whole match, or one capture of
    /// it where the rule names a group.
    fn span(&self, c: &regex::Captures<'_>) -> Option<(usize, usize)> {
        let m = match self.group {
            CaptureGroup::Whole => c.get(0)?,
            CaptureGroup::One(i) => c.get(i)?,
            CaptureGroup::FirstOf(groups) => groups.iter().find_map(|&i| c.get(i))?,
        };
        Some((m.start(), m.end()))
    }

    fn hits(&self, text: &str, kind: &str) -> Vec<Hit> {
        self.re
            .captures_iter(text)
            .filter_map(|c| {
                let (start, mut end) = self.span(&c)?;
                if start >= end {
                    return None;
                }
                if self.filter_non_secrets {
                    let quote = quote_before(text, start);
                    if quote.is_none() {
                        end = trim_unmatched_closing_delims(text, start, end);
                        if start >= end || text[start..end].chars().count() < 6 {
                            return None;
                        }
                    }
                    if is_non_secret_match(text, start, end, quote) {
                        return None;
                    }
                }
                Some(Hit { start, end, kind: kind.to_string() })
            })
            .collect()
    }
}

/// Shortest hidden value (in Unicode scalar values) eligible for global
/// re-matching outside its rule. Prevents tiny matches (e.g. `http://u:a@host`)
/// from rewriting ordinary text.
const MIN_REMATCH_LEN: usize = 4;

/// Hidden values shorter than this (in Unicode scalar values) require
/// identifier boundaries when re-matched globally so short words do not mangle
/// longer identifiers.
const BOUNDARY_REMATCH_LEN: usize = 8;

/// Common programming type names, language keywords, and placeholder literals
/// that frequently follow `password:`, `token:`, `secret:` in source code or
/// schemas and are not real credentials.
const NON_SECRET_LITERALS: &[&str] = &[
    "string", "number", "boolean", "object", "bigint", "symbol", "undefined", "unknown",
    "nullable", "integer", "double", "decimal", "dynamic", "option", "result", "future",
    "stream", "promise", "record", "buffer", "uint8array", "regexp", "function", "struct",
    "vector", "secret", "password", "passwd", "apikey", "api_key", "access_key",
    "private_key", "client_secret", "auth_token", "bearer", "refresh", "session", "cookie",
    "header", "default", "required", "optional", "example", "sample", "placeholder",
    "changeme", "redacted", "hidden", "masked", "removed", "invalid", "missing", "disabled",
    "enabled", "public", "private", "static", "export", "import", "return", "typeof",
    "readonly",
];

/// Generic wrapper type names commonly used in typed languages
/// (`Option<String>`, `Promise<string>`, `Record<string, ...>`).
const GENERIC_TYPE_NAMES: &[&str] = &[
    "option", "result", "promise", "array", "record", "map", "set", "list", "vec", "future",
    "stream", "nullable", "partial", "readonly", "required", "omit", "pick", "box", "arc",
    "rc", "secret",
];

/// Unquoted code property/env lookup prefixes that reference a variable rather
/// than carrying a hardcoded credential literal.
const CODE_EXPR_PREFIXES: &[&str] = &[
    "process.env.", "import.meta.env.", "os.environ", "os.getenv", "env.", "this.", "self.",
    "req.", "res.", "ctx.", "props.", "state.", "params.", "args.",
];

fn quote_before(text: &str, start: usize) -> Option<char> {
    match text[..start].chars().next_back() {
        Some(q @ ('"' | '\'')) => Some(q),
        _ => None,
    }
}

/// Strips trailing unmatched closing code delimiters (`)`, `}`, `]`) from an
/// unquoted match in O(n) time using precomputed open/close counts.
fn strip_unmatched_closing_delims(text: &str, start: usize, mut end: usize) -> usize {
    let (mut open_p, mut close_p) = (0usize, 0usize);
    let (mut open_b, mut close_b) = (0usize, 0usize);
    let (mut open_s, mut close_s) = (0usize, 0usize);
    for b in text[start..end].bytes() {
        match b {
            b'(' => open_p += 1,
            b')' => close_p += 1,
            b'{' => open_b += 1,
            b'}' => close_b += 1,
            b'[' => open_s += 1,
            b']' => close_s += 1,
            _ => {}
        }
    }
    loop {
        let slice = &text[start..end];
        let Some(last) = slice.as_bytes().last() else {
            break;
        };
        let excess = match last {
            b')' if close_p > open_p => {
                close_p -= 1;
                true
            }
            b'}' if close_b > open_b => {
                close_b -= 1;
                true
            }
            b']' if close_s > open_s => {
                close_s -= 1;
                true
            }
            _ => false,
        };
        if !excess {
            break;
        }
        end -= 1;
    }
    end
}

/// Strips trailing unmatched closing code delimiters (`)`, `}`, `]`, and a
/// single trailing `:` immediately after an unmatched closing delimiter such
/// as `function f(password: string): boolean`) without recursion.
fn trim_unmatched_closing_delims(text: &str, start: usize, end: usize) -> usize {
    if text[start..end].ends_with(':') {
        let without_colon = end - 1;
        let trimmed = strip_unmatched_closing_delims(text, start, without_colon);
        if trimmed < without_colon {
            return trimmed;
        }
    }
    strip_unmatched_closing_delims(text, start, end)
}

fn is_ascii_ident(s: &str) -> bool {
    let mut chars = s.chars();
    let Some(first) = chars.next() else {
        return false;
    };
    (first.is_ascii_alphabetic() || first == '_')
        && chars.all(|c| c.is_ascii_alphanumeric() || c == '_')
}

fn is_type_atom(s: &str) -> bool {
    let trimmed = s.strip_suffix('?').or_else(|| s.strip_suffix('!')).unwrap_or(s);
    let trimmed = trimmed.strip_suffix("[]").unwrap_or(trimmed);
    let lower = trimmed.to_ascii_lowercase();
    matches!(lower.as_str(), "null" | "void" | "any" | "never" | "int" | "str" | "bool")
        || NON_SECRET_LITERALS.contains(&lower.as_str())
}

fn is_template_placeholder(value: &str) -> bool {
    let inner = if let Some(s) = value.strip_prefix('<').and_then(|s| s.strip_suffix('>')) {
        s
    } else if let Some(s) = value.strip_prefix("{{").and_then(|s| s.strip_suffix("}}")) {
        s
    } else {
        return false;
    };
    !inner.is_empty()
        && inner.chars().all(|c| c.is_ascii_alphanumeric() || matches!(c, '_' | '-' | '.' | ' '))
}

fn is_env_var_ref(value: &str) -> bool {
    if let Some(rest) = value.strip_prefix('$') {
        let inner = rest.strip_prefix('{').and_then(|s| s.strip_suffix('}')).unwrap_or(rest);
        return is_ascii_ident(inner);
    }
    false
}

fn is_windows_env_ref(value: &str) -> bool {
    value
        .strip_prefix('%')
        .and_then(|s| s.strip_suffix('%'))
        .is_some_and(is_ascii_ident)
}

fn is_non_secret_match(text: &str, start: usize, end: usize, quote: Option<char>) -> bool {
    let value = &text[start..end];
    if value.trim().is_empty() {
        return true;
    }
    let lower = value.to_ascii_lowercase();
    if NON_SECRET_LITERALS.contains(&lower.as_str()) {
        return true;
    }
    if is_template_placeholder(value) {
        return true;
    }
    if quote.is_none() {
        // Comparison/arrow leftovers (`==`, `===`, `=>`) and unquoted env refs
        // (`$VAR`, `${VAR}`, `%VAR%`). Quoted `$VAR` (such as JSON
        // `{"password":"$MY_SECRET"}`) is kept conservative and redacted.
        if value.starts_with('=')
            || value.starts_with('>')
            || is_env_var_ref(value)
            || is_windows_env_ref(value)
        {
            return true;
        }
        // Nullable/array/union/intersection type annotations (`String?`,
        // `string[]`, `string|null`, `string|undefined`).
        if is_type_atom(value) {
            return true;
        }
        if (value.contains('|') || value.contains('&'))
            && value.split(['|', '&']).all(is_type_atom)
        {
            return true;
        }
        // Generic type annotations (`Option<String>`, `Record<string`).
        if let Some((outer, inner)) = value.split_once('<') {
            let outer_lower = outer.to_ascii_lowercase();
            let inner_trimmed = inner.trim_end_matches(['>', '?', '!']);
            if GENERIC_TYPE_NAMES.contains(&outer_lower.as_str())
                && !inner_trimmed.is_empty()
                && inner_trimmed.split([',', '|', '&']).all(|p| is_type_atom(p.trim()) || is_ascii_ident(p.trim()))
            {
                return true;
            }
        }
        // Scoped identifier paths (`Auth::TOKEN`, `std::string`).
        if value.contains("::") && value.split("::").all(is_ascii_ident) {
            return true;
        }
        if value.contains("->") && value.split("->").all(is_ascii_ident) {
            return true;
        }
        if CODE_EXPR_PREFIXES.iter().any(|p| value.starts_with(p)) {
            return true;
        }
    }
    false
}

fn is_ident_char(c: char) -> bool {
    c.is_alphanumeric() || c == '_'
}

fn has_word_boundaries(text: &str, start: usize, end: usize) -> bool {
    let value = &text[start..end];
    if value.chars().next().is_some_and(is_ident_char)
        && text[..start].chars().next_back().is_some_and(is_ident_char)
    {
        return false;
    }
    if value.chars().next_back().is_some_and(is_ident_char)
        && text[end..].chars().next().is_some_and(is_ident_char)
    {
        return false;
    }
    true
}

/// The shortest placeholder this module makes — `__SBM_` and its `__`. A tail
/// shorter than this is never held for one.
const MIN_PLACEHOLDER: usize = 4;

const PLACEHOLDER_START: &str = "__SBM_";

/// Sixteen hex characters, from the system's randomness.
///
/// Unguessable rather than merely unique: a model that writes a placeholder it
/// was not given must not be able to name one this redactor issued.
fn nonce() -> String {
    let mut buf = [0u8; 8];
    if getrandom::fill(&mut buf).is_err() {
        // A broken system; still unique within the process.
        buf = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_nanos() as u64)
            .unwrap_or(0)
            .to_le_bytes();
    }
    buf.iter().map(|b| format!("{b:02x}")).collect()
}

/// Whether [tail] could be the beginning of a placeholder nobody has been
/// given yet, which is what a redactor with no hidden values still has to
/// hold back.
fn looks_like_prefix(tail: &str) -> bool {
    PLACEHOLDER_START.starts_with(tail) || tail.starts_with(PLACEHOLDER_START)
}

/// The built-in rules: what is its own evidence.
///
/// Deliberately short. Each entry is a shape that cannot be an ordinary word
/// in an ordinary sentence. Adding a loose one here is how the feature starts
/// rewriting conversations it should leave alone.
const BUILTIN: &[BuiltinDef] = &[
    // A private key, whole: the base64 body would match nothing else.
    BuiltinDef {
        kind: "private_key",
        pattern: r"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----",
        group: CaptureGroup::Whole,
        filter_non_secrets: false,
    },
    // Vendor tokens: the prefix is the evidence, the length floor keeps a word
    // that merely starts with `sk-` out. `sk-ant-…` is covered by the `-`.
    BuiltinDef { kind: "api_key", pattern: r"\bsk-[A-Za-z0-9_\-]{16,}", group: CaptureGroup::Whole, filter_non_secrets: false },
    BuiltinDef { kind: "github_token", pattern: r"\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}", group: CaptureGroup::Whole, filter_non_secrets: false },
    BuiltinDef { kind: "github_token", pattern: r"\bgithub_pat_[A-Za-z0-9_]{20,}", group: CaptureGroup::Whole, filter_non_secrets: false },
    BuiltinDef { kind: "slack_token", pattern: r"\bxox[baprs]-[A-Za-z0-9\-]{10,}", group: CaptureGroup::Whole, filter_non_secrets: false },
    BuiltinDef { kind: "aws_key", pattern: r"\bAKIA[0-9A-Z]{16}\b", group: CaptureGroup::Whole, filter_non_secrets: false },
    BuiltinDef { kind: "gitlab_token", pattern: r"\bglpat-[A-Za-z0-9_\-]{20,}", group: CaptureGroup::Whole, filter_non_secrets: false },
    BuiltinDef { kind: "google_key", pattern: r"\bAIza[0-9A-Za-z_\-]{35}", group: CaptureGroup::Whole, filter_non_secrets: false },
    // Three base64url parts, the header always `{"`.
    BuiltinDef { kind: "jwt", pattern: r"\beyJ[A-Za-z0-9_\-]{8,}\.[A-Za-z0-9_\-]{8,}\.[A-Za-z0-9_\-]{8,}", group: CaptureGroup::Whole, filter_non_secrets: false },
    // Only the password: scheme, user and host are what the conversation is
    // about.
    BuiltinDef { kind: "url_password", pattern: r"://[^/\s:@]+:([^/\s@]+)@", group: CaptureGroup::One(1), filter_non_secrets: false },
    // `Authorization: Bearer …`, the token only.
    BuiltinDef { kind: "bearer_token", pattern: r"(?i)\bbearer\s+([A-Za-z0-9._~+/\-]{16,}=*)", group: CaptureGroup::One(1), filter_non_secrets: false },
    // `key=value` / `key: value` where the key names a credential; only the
    // value is replaced. The leading class anchors the key without a
    // lookbehind, so `DB_PASSWORD=` reads as the key it is. `pwd` is not a
    // key here: `PWD=/home/…` is in every environment dump.
    // Quoted branches allow spaces/tabs (passphrases), keep escaped quotes
    // (`\"`, `\'`) atomic, and allow the opposite quote character inside the value.
    // The closing quote may be missing: a screen cuts a long line, a program's
    // output is cut, a value goes on in the next line. What is there is secret
    // all the same.
    BuiltinDef {
        kind: "secret",
        pattern: r#"(?i)(?:^|[^A-Za-z0-9])(?:password|passwd|secret|token|api[_\-]?key|access[_\-]?key|private[_\-]?key|client[_\-]?secret|auth[_\-]?token|bearer)\b["']?\s*[:=]\s*(?:"((?:\\[^\r\n]|[^"\\\r\n]){6,})"?|'((?:\\[^\r\n]|[^'\\\r\n]){6,})'?|([^\s'",;]{6,}))"#,
        group: CaptureGroup::FirstOf(&[1, 2, 3]),
        filter_non_secrets: true,
    },
];

impl Redactor {
    /// `Err` naming every rule that does not compile.
    pub fn new(settings: &Settings) -> Result<Self, String> {
        let mut r = Self::empty();
        r.apply(settings)?;
        Ok(r)
    }

    /// [settings] without the rules that do not compile, and why each one
    /// was left out: what a stored setting starts with, where refusing to
    /// start would leave no Agent over a typo.
    pub fn lenient(settings: &Settings) -> (Self, Vec<String>) {
        let mut r = Self::empty();
        let errors = r.apply_lenient(settings);
        (r, errors)
    }

    /// [Redactor::apply] without the rules that do not compile, answering why
    /// each was left out: a bad rule costs itself, never the rest.
    pub fn apply_lenient(&mut self, settings: &Settings) -> Vec<String> {
        let (rules, errors) = compile(settings);
        self.install(rules, settings);
        errors
    }

    fn empty() -> Self {
        Self {
            rules: Vec::new(),
            allow: Vec::new(),
            handles: Vec::new(),
            enabled: false,
            hidden: HashMap::new(),
            restore: HashMap::new(),
            ordered: Vec::new(),
            counts: HashMap::new(),
            hits: HashMap::new(),
        }
    }

    /// Replaces the rules, keeping what was already hidden restorable: a
    /// placeholder handed out earlier must not be stranded in the
    /// conversation. A rule that does not compile leaves the ones in force.
    pub fn apply(&mut self, settings: &Settings) -> Result<(), String> {
        let (rules, errors) = compile(settings);
        if !errors.is_empty() {
            return Err(errors.join("; "));
        }
        self.install(rules, settings);
        Ok(())
    }

    fn install(&mut self, rules: Vec<(Compiled, String)>, settings: &Settings) {
        self.rules = rules;
        self.allow = settings.allow.iter().filter(|a| !a.is_empty()).cloned().collect();
        self.handles = settings.handles.iter().filter(|h| !h.is_empty()).cloned().collect();
        self.enabled = settings.enabled;
    }

    /// Turns the rules off or on for what is sent from now on.
    ///
    /// What was already hidden stays restorable: a conversation the model was
    /// sent with placeholders in it still answers with them.
    pub fn set_enabled(&mut self, enabled: bool) {
        self.enabled = enabled;
    }

    /// [text] with every secret replaced, and the placeholders this turn added.
    ///
    /// Longest match wins where two rules overlap, so a private key is one
    /// placeholder rather than a block plus a field inside it.
    pub fn redact(&mut self, text: &str) -> String {
        if !self.enabled || text.is_empty() || (self.rules.is_empty() && self.hidden.is_empty()) {
            return text.to_string();
        }
        let mut hits = Vec::new();
        for (rule, kind) in &self.rules {
            hits.extend(rule.hits(text, kind));
        }
        // A value hidden once is hidden wherever it comes up again: an answer
        // put back quotes it without the `password=` that matched it first.
        for value in self.hidden.keys() {
            let char_len = value.chars().count();
            if char_len < MIN_REMATCH_LEN {
                continue;
            }
            let require_boundary = char_len < BOUNDARY_REMATCH_LEN;
            for (start, v) in text.match_indices(value.as_str()) {
                let end = start + v.len();
                if require_boundary && !has_word_boundaries(text, start, end) {
                    continue;
                }
                hits.push(Hit { start, end, kind: String::new() });
            }
        }
        if hits.is_empty() {
            return text.to_string();
        }
        // Leftmost, and the longest at a given start; an overlap inside one
        // already taken is dropped.
        hits.sort_by(|a, b| a.start.cmp(&b.start).then(b.end.cmp(&a.end)));
        let mut taken: Vec<Hit> = Vec::new();
        let mut end = 0;
        for hit in hits {
            if hit.start < end {
                continue;
            }
            end = hit.end;
            taken.push(hit);
        }

        let mut out = String::with_capacity(text.len());
        let mut at = 0;
        for hit in taken {
            let value = &text[hit.start..hit.end];
            if self.allow.iter().any(|a| value.contains(a.as_str())) {
                continue;
            }
            // A host's own handle: the model is meant to hold this, and the
            // host trades it back for the value it stands for.
            if self.handles.iter().any(|h| value.trim().starts_with(h.as_str())) {
                continue;
            }
            out.push_str(&text[at..hit.start]);
            out.push_str(&self.placeholder(value, &hit.kind));
            at = hit.end;
        }
        out.push_str(&text[at..]);
        out
    }

    fn placeholder(&mut self, value: &str, kind: &str) -> String {
        if let Some(existing) = self.hidden.get(value) {
            return existing.clone();
        }
        let n = {
            let c = self.counts.entry(kind.to_string()).or_insert(0);
            *c += 1;
            *c
        };
        // Letters, digits and `_` only, so it survives being quoted back.
        let label: String = kind
            .chars()
            .map(|c| if c.is_ascii_alphanumeric() { c.to_ascii_uppercase() } else { '_' })
            .collect();
        // The nonce keeps a placeholder from being a way in: one a model or
        // a fetched page guesses restores nothing.
        let nonce = nonce();
        let placeholder = format!("__SBM_{label}_{n}_{nonce}__");
        self.hidden.insert(value.to_string(), placeholder.clone());
        self.restore.insert(placeholder.clone(), value.to_string());
        // Kept longest first, so `_10_` is not eaten by `_1_`.
        let at = self.ordered.partition_point(|p| p.len() >= placeholder.len());
        self.ordered.insert(at, placeholder.clone());
        *self.hits.entry(kind.to_string()).or_insert(0) += 1;
        placeholder
    }

    /// [text] with each placeholder replaced by what it hid. A placeholder
    /// split across two chunks never matches, which is what makes streaming
    /// safe: a caller restores what it can and keeps the rest for the next.
    pub fn restore_in(&self, text: &str) -> String {
        if self.restore.is_empty() {
            return text.to_string();
        }
        let mut out = text.to_string();
        // Longest first, so `_10_` is not eaten by `_1_`.
        for placeholder in &self.ordered {
            if out.contains(placeholder.as_str()) {
                let value = &self.restore[placeholder];
                out = out.replace(placeholder.as_str(), value);
            }
        }
        out
    }

    /// [json] with each placeholder put back *as a JSON value*: a secret with
    /// a quote or a newline in it is escaped, so the document still parses.
    ///
    /// What a `Result` carries is JSON, and a PEM key pasted into it
    /// unescaped would break every reader downstream.
    pub fn restore_json(&self, json: &str) -> String {
        if self.restore.is_empty() {
            return json.to_string();
        }
        let mut out = json.to_string();
        for placeholder in &self.ordered {
            if out.contains(placeholder.as_str()) {
                let value = &self.restore[placeholder];
                out = out.replace(placeholder.as_str(), &escape_json(value));
            }
        }
        out
    }

    /// The end of the last issued placeholder in [text] that starts before
    /// [at] and ends after it.
    fn placeholder_across(&self, text: &str, at: usize) -> Option<usize> {
        self.ordered
            .iter()
            .flat_map(|p| text.match_indices(p.as_str()).map(|(i, m)| (i, i + m.len())))
            .filter(|&(start, end)| start < at && at < end)
            .map(|(_, end)| end)
            .max()
    }

    /// [text], a value about to be stored, with each placeholder put back: as
    /// a JSON value when [text] is a JSON document (including nested JSON
    /// strings such as `json_each(?)` batch payloads), as it is otherwise.
    pub fn restore_stored(&self, text: &str) -> String {
        if self.restore.is_empty() || !text.contains(PLACEHOLDER_START) {
            return text.to_string();
        }
        match serde_json::from_str::<serde_json::Value>(text) {
            Ok(mut value) => {
                self.restore_json_value(&mut value);
                serde_json::to_string(&value).unwrap_or_else(|_| self.restore_json(text))
            }
            Err(_) => self.restore_in(text),
        }
    }

    fn restore_json_value(&self, value: &mut serde_json::Value) {
        match value {
            serde_json::Value::String(s) => {
                if s.contains(PLACEHOLDER_START) {
                    *s = self.restore_stored(s);
                }
            }
            serde_json::Value::Array(items) => {
                for item in items {
                    self.restore_json_value(item);
                }
            }
            serde_json::Value::Object(map) => {
                let mut rebuilt = serde_json::Map::with_capacity(map.len());
                for (mut k, mut v) in std::mem::take(map) {
                    if k.contains(PLACEHOLDER_START) {
                        k = self.restore_in(&k);
                    }
                    self.restore_json_value(&mut v);
                    rebuilt.insert(k, v);
                }
                *map = rebuilt;
            }
            _ => {}
        }
    }

    /// How many of each kind were hidden since the last call, or None when
    /// nothing was: a caller reports a turn that hid something, once.
    pub fn take_report(&mut self) -> Option<HashMap<String, usize>> {
        (!self.hits.is_empty()).then(|| std::mem::take(&mut self.hits))
    }

    /// How many bytes at the end of [text] could still turn into one of this
    /// redactor's placeholders.
    ///
    /// A placeholder is `__SBM_…__`, so a tail holding no `_` cannot be one,
    /// and the answer is usually zero. Nothing longer than the longest
    /// placeholder this redactor has handed out is ever a prefix of one.
    pub fn partial_placeholder_len(&self, text: &str) -> usize {
        if !text.ends_with(|c: char| c == '_' || c.is_ascii_alphanumeric()) {
            return 0;
        }
        let longest = self
            .restore
            .keys()
            .map(|p| p.len())
            .max()
            .unwrap_or(0)
            .max(MIN_PLACEHOLDER);
        let bytes = text.as_bytes();
        let cap = longest.min(bytes.len());
        // Right to left from the longest tail that could fit, so the longest
        // real prefix wins.
        for len in (1..=cap).rev() {
            // A cut inside a character is not a prefix of anything, and
            // slicing there would panic. Placeholders are ASCII.
            let at = bytes.len() - len;
            if !text.is_char_boundary(at) {
                continue;
            }
            let tail = &text[at..];
            if self.restore.keys().any(|p| p.starts_with(tail)) || looks_like_prefix(tail) {
                return len;
            }
        }
        0
    }
}

/// [value] as the inside of a JSON string.
///
/// Written here rather than through `serde_json` so that a placeholder inside
/// a longer string is put back without the surrounding document being walked
/// and re-serialised on every chunk.
fn escape_json(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    for c in value.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

/// Puts placeholders back in a stream, where one may straddle two chunks.
///
/// A chunk boundary falls anywhere: inside a placeholder, and — because a body
/// arrives as bytes — inside a multi-byte character. Both are held back until
/// the next chunk says what they were, so nothing is shown half-restored and
/// no byte is dropped.
///
/// Only the longest tail that could still become a placeholder is held, so a
/// stream with no placeholders in it comes straight through.
#[derive(Default)]
pub struct StreamRestorer {
    /// Bytes not yet decoded into text: an incomplete character.
    undecoded: Vec<u8>,
    /// Decoded text held back because it could still be the start of a
    /// placeholder.
    held: String,
    /// Whether the stream is a JSON document, where a value with a quote or a
    /// newline in it has to be escaped to keep the document readable. Off for
    /// text that is handed over as it is, such as a streamed answer's delta,
    /// whose own JSON wrapper escapes it afterwards.
    json: bool,
}

impl StreamRestorer {
    /// For a stream that is text: a streamed answer.
    pub fn new() -> Self {
        Self::default()
    }

    /// For a stream that is a JSON document: a response body.
    pub fn new_json() -> Self {
        Self { json: true, ..Self::default() }
    }

    /// [chunk] with every complete placeholder restored; an unfinished one
    /// waits for the next chunk.
    pub fn push(&mut self, chunk: &[u8], redactor: &Redactor) -> Vec<u8> {
        self.undecoded.extend_from_slice(chunk);
        let mut text = std::mem::take(&mut self.held);
        let valid = match std::str::from_utf8(&self.undecoded) {
            Ok(t) => {
                text.push_str(t);
                self.undecoded.clear();
                return self.emit(text, redactor);
            }
            Err(e) => e.valid_up_to(),
        };
        let (valid, rest) = self.undecoded.split_at(valid);
        text.push_str(&String::from_utf8_lossy(valid));
        self.undecoded = rest.to_vec();
        self.emit(text, redactor)
    }

    /// Whatever was held, at the end of the body.
    pub fn finish(&mut self, redactor: &Redactor) -> Vec<u8> {
        let mut text = std::mem::take(&mut self.held);
        if !self.undecoded.is_empty() {
            text.push_str(&String::from_utf8_lossy(&self.undecoded));
            self.undecoded.clear();
        }
        self.restore(&text, redactor).into_bytes()
    }

    /// Restores what is complete and keeps the tail that could still be a
    /// placeholder.
    fn emit(&mut self, text: String, redactor: &Redactor) -> Vec<u8> {
        let mut split = text.len() - redactor.partial_placeholder_len(&text);
        // A tail starting inside a whole placeholder is not the start of one:
        // holding it would cut that placeholder in two, and neither half
        // restores.
        if let Some(end) = redactor.placeholder_across(&text, split) {
            split = text.len() - redactor.partial_placeholder_len(&text[end..]);
        }
        let out = self.restore(&text[..split], redactor);
        self.held = text[split..].to_string();
        out.into_bytes()
    }

    fn restore(&self, text: &str, redactor: &Redactor) -> String {
        match self.json {
            true => redactor.restore_json(text),
            false => redactor.restore_in(text),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// What a placeholder for [kind] and [n] looks like, with the nonce left
    /// out: a test asserts the shape, never the random part.
    fn shape(kind: &str, n: usize) -> String {
        format!("__SBM_{kind}_{n}_")
    }

    /// Whether [text] holds exactly one placeholder whose kind and number are
    /// [kind] and [n].
    fn is_placeholder(text: &str, kind: &str, n: usize) -> bool {
        let Some(start) = text.find(PLACEHOLDER_START) else { return false };
        let inside = &text[start + PLACEHOLDER_START.len()..];
        let head = &shape(kind, n)[PLACEHOLDER_START.len()..];
        if !inside.starts_with(head) {
            return false;
        }
        let nonce = &inside[head.len()..];
        nonce.len() > 16
            && nonce.ends_with("__")
            && nonce[..nonce.len() - 2].chars().all(|c| c.is_ascii_hexdigit())
    }

    fn redactor() -> Redactor {
        Redactor::new(&Settings::conservative()).unwrap()
    }

    #[test]
    fn a_private_key_is_one_placeholder() {
        let mut r = redactor();
        let key = "-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1rZXk\n-----END OPENSSH PRIVATE KEY-----";
        let out = r.redact(&format!("my key:\n{key}\nthanks"));
        assert!(out.starts_with("my key:\n__SBM_PRIVATE_KEY_1_"), "{out}");
        assert!(out.ends_with("__\nthanks"), "{out}");
        assert_eq!(r.restore_in(&out), format!("my key:\n{key}\nthanks"));
    }

    #[test]
    fn vendor_tokens_are_recognised() {
        let mut r = redactor();
        let out = r.redact("use ghp_abcdefghijklmnopqrstuvwxyz012345 and sk-proj-abcdefghijklmnopqrst");
        assert!(out.starts_with("use __SBM_GITHUB_TOKEN_1_"), "{out}");
        assert!(out.contains(" and __SBM_API_KEY_1_"), "{out}");
        assert!(!out.contains("ghp_") && !out.contains("sk-proj-"), "{out}");
    }

    #[test]
    fn an_ordinary_word_that_starts_like_a_token_is_left_alone() {
        let mut r = redactor();
        assert_eq!(r.redact("sk-learn is a Python library"), "sk-learn is a Python library");
    }

    #[test]
    fn a_url_keeps_everything_but_the_password() {
        let mut r = redactor();
        let out = r.redact("postgres://app:hunter2@db:5432/main");
        assert!(out.starts_with("postgres://app:__SBM_URL_PASSWORD_1_"), "{out}");
        assert!(out.ends_with("@db:5432/main"), "{out}");
        assert!(!out.contains("hunter2"), "{out}");
    }

    #[test]
    fn a_quoted_secret_cut_before_its_closing_quote_is_hidden() {
        let mut r = redactor();
        for text in [
            "password=\"hunter2passlong",
            "API_KEY='hunter2 pass long",
            "token: \"hunter2passlong\nnext line",
            "{\"client_secret\": \"hunter2-\\\"-passlong",
        ] {
            let out = r.redact(text);
            assert!(!out.contains("hunter2"), "{text} -> {out}");
            assert!(!out.contains("long"), "{text} -> {out}");
        }
        // The closing quote stays where there is one, and so does what follows.
        let out = r.redact("password=\"hunter2passlong\" user=\"app\"");
        assert!(out.ends_with("\" user=\"app\""), "{out}");
    }

    #[test]
    fn a_named_field_is_hidden_by_its_value() {
        let mut r = redactor();
        let a = r.redact("DB_PASSWORD=hunter2pass");
        assert!(a.starts_with("DB_PASSWORD=__SBM_SECRET_1_"), "{a}");
        assert!(!a.contains("hunter2pass"), "{a}");
        let b = r.redact("token: abcdef123456");
        assert!(b.starts_with("token: __SBM_SECRET_2_"), "{b}");
        assert!(!b.contains("abcdef123456"), "{b}");
    }

    // `PWD=` is in every environment dump, and a path is no secret.
    #[test]
    fn the_working_directory_is_left_alone() {
        let mut r = redactor();
        assert_eq!(r.redact("PWD=/home/lk/proj\npwd: /srv/app"), "PWD=/home/lk/proj\npwd: /srv/app");
    }

    #[test]
    fn a_bearer_token_is_hidden_and_the_header_kept() {
        let mut r = redactor();
        let out = r.redact("curl -H 'Authorization: Bearer abcdef0123456789abcdef'");
        assert!(out.starts_with("curl -H 'Authorization: Bearer __SBM_BEARER_TOKEN_1_"), "{out}");
        assert!(!out.contains("abcdef0123456789abcdef"), "{out}");
    }

    #[test]
    fn a_group_the_pattern_lacks_is_refused() {
        let settings = Settings {
            custom: vec![Rule { pattern: "ZZZ([0-9]+)".into(), group: Some(2), name: Some("mine".into()), enabled: None }],
            ..Settings::conservative()
        };
        let err = check(&settings).unwrap_err();
        assert!(err.contains("mine") && err.contains("group 2"), "{err}");
    }

    // What a stored setting starts with: the bad rule is left out, and
    // everything else it says still holds.
    #[test]
    fn lenient_drops_only_the_rule_that_does_not_compile() {
        let (mut r, errors) = Redactor::lenient(&Settings {
            handles: vec!["sec_".into()],
            off: vec!["aws_key".into()],
            custom: vec![
                Rule { pattern: "(unclosed".into(), group: None, name: Some("bad".into()), enabled: None },
                Rule { pattern: r"\bZZZ[0-9]{4}\b".into(), group: None, name: Some("mine".into()), enabled: None },
            ],
            ..Settings::conservative()
        });
        assert_eq!(errors.len(), 1, "{errors:?}");
        assert!(errors[0].contains("bad"));
        assert_eq!(r.redact("AKIAABCDEFGHIJKLMNOP"), "AKIAABCDEFGHIJKLMNOP");
        assert!(r.redact("ZZZ1234").starts_with("__SBM_MINE_1_"));
        assert_eq!(r.redact("token: sec_abcdefghijkl"), "token: sec_abcdefghijkl");
    }

    #[test]
    fn the_same_secret_keeps_one_placeholder() {
        let mut r = redactor();
        let a = r.redact("AKIAABCDEFGHIJKLMNOP");
        let b = r.redact("again AKIAABCDEFGHIJKLMNOP");
        assert!(is_placeholder(&a, "AWS_KEY", 1), "{a}");
        assert_eq!(b, format!("again {a}"));
        assert_eq!(r.take_report().unwrap().get("aws_key"), Some(&1));
    }

    #[test]
    fn turning_it_off_stops_hiding_but_keeps_what_was_hidden() {
        let mut r = redactor();
        let out = r.redact("AKIAABCDEFGHIJKLMNOP");
        r.set_enabled(false);
        assert_eq!(r.redact("AKIAABCDEFGHIJKLMNOP"), "AKIAABCDEFGHIJKLMNOP");
        // The placeholder the model was already sent still comes back.
        assert_eq!(r.restore_in(&out), "AKIAABCDEFGHIJKLMNOP");
    }

    #[test]
    fn a_new_rule_set_keeps_what_was_hidden() {
        let mut r = Redactor::new(&Settings { enabled: true, allow: vec![], handles: vec![], off: vec![], custom: vec![] }).unwrap();
        let hidden = r.redact("AKIAABCDEFGHIJKLMNOP");
        r.apply(&Settings {
            enabled: true,
            allow: Vec::new(),
            handles: vec!["sec_".into()],
            off: Vec::new(),
            custom: vec![Rule {
                pattern: r"\bZZZ[0-9]{4}\b".into(),
                group: None,
                name: Some("mine".into()),
                enabled: None,
            }],
        })
        .unwrap();
        let out = r.redact("code ZZZ1234");
        assert!(out.starts_with("code __SBM_MINE_1_"), "{out}");
        assert_eq!(r.restore_in(&hidden), "AKIAABCDEFGHIJKLMNOP");
    }

    #[test]
    fn a_rule_that_does_not_compile_leaves_the_old_ones_in_force() {
        let mut r = redactor();
        let before = r.redact("AKIAABCDEFGHIJKLMNOP");
        let failed = r.apply(&Settings {
            enabled: true,
            allow: Vec::new(),
            handles: Vec::new(),
            off: Vec::new(),
            custom: vec![Rule { pattern: "(unclosed".into(), group: None, name: None, enabled: None }],
        });
        assert!(failed.is_err());
        assert_eq!(r.redact("AKIAABCDEFGHIJKLMNOP"), before);
    }

    // The one property that keeps a placeholder from being a way in: only
    // what this redactor issued comes back. A model that writes
    // `__SBM_GITHUB_TOKEN_1__` gets its own text back, not somebody's token.
    #[test]
    fn a_guessed_placeholder_restores_nothing() {
        let mut r = redactor();
        let token = "ghp_abcdefghijklmnopqrstuvwxyz012345";
        r.redact(token);
        for guess in [
            "__SBM_GITHUB_TOKEN_1__",
            "__SBM_GITHUB_TOKEN_1_0000000000000000__",
            "__SBM_GITHUB_TOKEN_2__",
            "__SBM_SECRET_1__",
        ] {
            assert_eq!(r.restore_in(guess), guess, "{guess} was taken for one of ours");
        }
    }

    // What a `Result` carries is JSON: a PEM key put back unescaped breaks
    // every reader downstream.
    // A stored chat outlives the nonces: it keeps the values, escaped where
    // it is JSON.
    #[test]
    fn a_stored_value_is_restored_as_what_it_is() {
        let mut r = redactor();
        let key = "-----BEGIN OPENSSH PRIVATE KEY-----\nb3Blbn\"\\x\n-----END OPENSSH PRIVATE KEY-----";
        let p = r.redact(key);
        let doc = format!(r#"{{"text":"{p}"}}"#);
        let parsed: serde_json::Value = serde_json::from_str(&r.restore_stored(&doc)).unwrap();
        assert_eq!(parsed["text"], key);
        // Nested JSON batch rows (as `pi-durable` writes via `json_each(?)`)
        // must preserve valid JSON after the outer array string is unpacked.
        let batch = serde_json::to_string(&serde_json::json!([[1, doc]])).unwrap();
        let restored_batch: serde_json::Value =
            serde_json::from_str(&r.restore_stored(&batch)).unwrap();
        let inner = restored_batch[0][1].as_str().unwrap();
        let inner_parsed: serde_json::Value = serde_json::from_str(inner).unwrap();
        assert_eq!(inner_parsed["text"], key);
        assert_eq!(r.restore_stored(&format!("plain {p}")), format!("plain {key}"));
    }

    #[test]
    fn a_secret_is_put_back_escaped_for_json() {
        let mut r = redactor();
        let key = "-----BEGIN OPENSSH PRIVATE KEY-----\nb3Blbn\n-----END OPENSSH PRIVATE KEY-----";
        let placeholder = r.redact(key);
        let doc = format!(r#"{{"text":"{placeholder}"}}"#);
        let restored = r.restore_json(&doc);
        let parsed: serde_json::Value = serde_json::from_str(&restored).unwrap();
        assert_eq!(parsed["text"], key);
    }

    #[test]
    fn a_report_comes_once_and_names_no_value() {
        let mut r = redactor();
        assert!(r.take_report().is_none());
        r.redact("AKIAABCDEFGHIJKLMNOP and ghp_abcdefghijklmnopqrstuvwxyz012345");
        let report = r.take_report().unwrap();
        assert_eq!(report.get("aws_key"), Some(&1));
        assert_eq!(report.get("github_token"), Some(&1));
        // Taken: the same turn is not reported twice.
        assert!(r.take_report().is_none());
    }

    // The app hands the model a handle it keeps the value behind, so hiding
    // the handle would leave the app unable to trade it back.
    #[test]
    fn a_hosts_handle_is_not_a_secret() {
        let mut r = Redactor::new(&Settings {
            enabled: true,
            allow: Vec::new(),
            handles: vec!["sec_".into()],
            off: Vec::new(),
            custom: Vec::new(),
        })
        .unwrap();
        assert_eq!(
            r.redact(r#"{"pw":{"secret":"sec_abcdefghijkl"}}"#),
            r#"{"pw":{"secret":"sec_abcdefghijkl"}}"#
        );
        // Everything else is still hidden.
        let out = r.redact("token: hunter2hunter2");
        assert!(out.starts_with("token: __SBM_SECRET_1_"), "{out}");
        assert!(!out.contains("hunter2"), "{out}");
    }

    #[test]
    fn allowed_values_are_left_alone() {
        let mut r = Redactor::new(&Settings {
            enabled: true,
            allow: vec!["hunter2".into()],
            handles: Vec::new(),
            off: Vec::new(),
            custom: Vec::new(),
        })
        .unwrap();
        assert_eq!(r.redact("postgres://app:hunter2@db/main"), "postgres://app:hunter2@db/main");
    }

    #[test]
    fn a_custom_rule_is_reported_when_it_does_not_compile() {
        let err = Redactor::new(&Settings {
            enabled: true,
            allow: Vec::new(),
            handles: Vec::new(),
            off: Vec::new(),
            custom: vec![Rule { pattern: "(unclosed".into(), group: None, name: Some("mine".into()), enabled: None }],
        });
        assert!(err.is_err());
        assert!(err.err().unwrap().contains("mine"));
    }

    #[test]
    fn a_placeholder_split_across_chunks_is_restored() {
        let mut r = redactor();
        let redacted = r.redact("key AKIAABCDEFGHIJKLMNOP done");
        let bytes = redacted.as_bytes();
        // Every split point, including inside the placeholder itself.
        for at in 0..bytes.len() {
            let mut s = StreamRestorer::new();
            let mut out = s.push(&bytes[..at], &r);
            out.extend(s.push(&bytes[at..], &r));
            out.extend(s.finish(&r));
            assert_eq!(
                String::from_utf8(out).unwrap(),
                "key AKIAABCDEFGHIJKLMNOP done",
                "split at {at}"
            );
        }
    }

    // `__` closing a placeholder, then `_`: the tail `__` reads as the start
    // of another, and held, it would leave this one cut in two.
    #[test]
    fn a_placeholder_followed_by_an_underscore_is_restored() {
        let mut r = redactor();
        let p = r.redact("AKIAABCDEFGHIJKLMNOP");
        let mut s = StreamRestorer::new();
        let mut out = s.push(format!("key {p}_").as_bytes(), &r);
        out.extend(s.finish(&r));
        assert_eq!(String::from_utf8(out).unwrap(), "key AKIAABCDEFGHIJKLMNOP_");
    }

    // The answer is put back before it is stored, so the next turn sends the
    // value again, in words no rule matches.
    #[test]
    fn a_value_hidden_once_stays_hidden_in_any_words() {
        let mut r = redactor();
        let first = r.redact("password=hunter22pass");
        let p = first.strip_prefix("password=").unwrap();
        let answer = r.restore_in(&format!("set to {p}"));
        assert_eq!(answer, "set to hunter22pass");
        let next = r.redact(&format!("you said {answer}"));
        assert_eq!(next, format!("you said set to {p}"));
        // Off still sends everything.
        r.set_enabled(false);
        assert_eq!(r.redact("hunter22pass"), "hunter22pass");
    }

    #[test]
    fn a_character_split_across_chunks_survives() {
        let r = redactor();
        let text = "温度 25°C";
        let bytes = text.as_bytes();
        for at in 0..bytes.len() {
            let mut s = StreamRestorer::new();
            let mut out = s.push(&bytes[..at], &r);
            out.extend(s.push(&bytes[at..], &r));
            out.extend(s.finish(&r));
            assert_eq!(String::from_utf8(out).unwrap(), text, "split at {at}");
        }
    }

    #[test]
    fn a_stream_with_nothing_hidden_is_passed_straight_through() {
        let r = redactor();
        let mut s = StreamRestorer::new();
        let out = s.push(b"{\"cpu\": 12.5}", &r);
        assert_eq!(String::from_utf8(out).unwrap(), "{\"cpu\": 12.5}");
        assert!(s.finish(&r).is_empty());
    }

    // What `engine.rs` runs on a tool call before the host sees it: the model
    // only ever saw placeholders, so an argument it wrote with one in it is
    // the app's own secret being handed to a tool.
    #[test]
    fn a_tool_call_argument_is_put_back() {
        let mut r = redactor();
        r.redact("AKIAABCDEFGHIJKLMNOP");
        let args = r#"{"tz":"AKIAABCDEFGHIJKLMNOP"}"#;
        let redacted = r.restore_in(args).replace("AKIAABCDEFGHIJKLMNOP", "x");
        assert_eq!(redacted, r#"{"tz":"x"}"#);
        // The placeholder the model would have written is what is put back.
        let placeholder = r.redact("AKIAABCDEFGHIJKLMNOP");
        let from_model = format!(r#"{{"tz":"{placeholder}"}}"#);
        assert_eq!(r.restore_in(&from_model), args);
    }

    #[test]
    fn restoring_takes_the_longest_first() {
        let mut r = redactor();
        // Ten distinct keys, so the tenth placeholder is `_10_`: taken as a
        // prefix, `_1` would be found inside it.
        for c in b'A'..=b'J' {
            r.redact(&format!("AKIA{}", (c as char).to_string().repeat(16)));
        }
        // The placeholders this redactor issued, so the nonce is the real
        // one: `_10_` must not be taken for `_1_`.
        let ten = r.redact("AKIAJJJJJJJJJJJJJJJJ");
        let one = r.redact("AKIAAAAAAAAAAAAAAAAA");
        let text = format!("{ten} and {one}");
        assert_eq!(
            r.restore_in(&text),
            "AKIAJJJJJJJJJJJJJJJJ and AKIAAAAAAAAAAAAAAAAA"
        );
    }

    #[test]
    fn code_type_annotations_and_expressions_are_not_secrets() {
        let mut r = redactor();
        let code = r#"
interface AuthConfig {
  password: string;
  token: string;
  secret: string | undefined;
  compact: string;
  password: string|null;
  secret: string|undefined;
  password: String?;
  token: String!;
  apiKey: boolean;
  refresh: number;
}
function verify(token: string, password: string): boolean {
  const secret = process.env.JWT_SECRET;
  const envRef = $JWT_SECRET;
  const typed: Option<String> = Auth::TOKEN;
  const arr: string[] = [];
  if (password === expectedPassword) return true;
  const doc = { password: "string", token: "<your-token>", secret: "{{SECRET}}" };
  return token == this.token;
}
"#;
        assert_eq!(r.redact(code), code);
        assert!(r.take_report().is_none());

        // Real credentials — quoted with cross-quotes, escapes, `$`/`%`/`=`,
        // bcrypt/crypt hashes, and unquoted values with parens/angle brackets —
        // must all be redacted in full and restore cleanly.
        let cases = [
            ("DB_PASSWORD=hunter2pass", "hunter2pass"),
            (r#"password="p@ss(123);!""#, "p@ss(123);!"),
            (r#"token: 'real_secret_val99'"#, "real_secret_val99"),
            (r#"password="it's_secret123""#, "it's_secret123"),
            (r#"password='my"secret"pass'"#, r#"my"secret"pass"#),
            (r#"password='$ecretPass123'"#, "$ecretPass123"),
            (r#"{"password":"$MY_SECRET"}"#, "$MY_SECRET"),
            (r#"password="correct horse battery staple""#, "correct horse battery staple"),
            (r#"password="$2b$12$abcdefghijklmno""#, "$2b$12$abcdefghijklmno"),
            (r#"password="===secret===""#, "===secret==="),
            (r#"password="%21mySecret""#, "%21mySecret"),
            ("DB_PASSWORD=$6$salt$hashvalue", "$6$salt$hashvalue"),
            ("DB_PASSWORD=$uperSecret99!", "$uperSecret99!"),
            ("DB_PASSWORD=ab(cd)ef", "ab(cd)ef"),
            ("DB_PASSWORD=myP@ss(123)", "myP@ss(123)"),
            ("DB_PASSWORD=abcdef(x)", "abcdef(x)"),
            ("DB_PASSWORD=hunter2pass<1>", "hunter2pass<1>"),
            ("(DB_PASSWORD=hunter2pass)", "hunter2pass"),
            ("DB_PASSWORD=secret!!!", "secret!!!"),
            ("password=string!!", "string!!"),
        ];
        for (input, secret) in cases {
            let mut r = redactor();
            let out = r.redact(input);
            assert!(!out.contains(secret), "failed to redact {secret:?} in {input:?} -> {out:?}");
            assert_eq!(r.restore_in(&out), input, "failed to restore {input:?}");
        }

        // Balanced paren trimming preserves outer `)` when the secret itself contains `(...)`.
        let mut r = redactor();
        let nested = "(DB_PASSWORD=myP@ss(123))";
        let nested_out = r.redact(nested);
        assert!(nested_out.starts_with("(DB_PASSWORD=__SBM_SECRET_1_"), "{nested_out}");
        assert!(nested_out.ends_with("__)"), "outer paren should stay outside placeholder: {nested_out}");
        assert_eq!(r.restore_in(&nested_out), nested);

        // Long trailing colon or closer runs must stay O(n) and not overflow the stack.
        let mut r = redactor();
        let many_colons = format!("password=abcdef{}", ":".repeat(50_000));
        let many_out = r.redact(&many_colons);
        assert!(many_out.starts_with("password=__SBM_SECRET_1_"), "{many_out}");
        assert_eq!(r.restore_in(&many_out), many_colons);

        let mut r = redactor();
        let many_parens = format!("password=abcdef{}", ")".repeat(50_000));
        let parens_out = r.redact(&many_parens);
        assert!(parens_out.starts_with("password=__SBM_SECRET_1_"), "{parens_out}");
        assert!(parens_out.ends_with(&")".repeat(50_000)));
        assert_eq!(r.restore_in(&parens_out), many_parens);

        // JSON-escaped quotes inside a quoted string must stay valid JSON and
        // must not leak the suffix after `\"`.
        let mut r = redactor();
        let json_payload = r#"{"password":"abcdef\"ghijkl"}"#;
        let out = r.redact(json_payload);
        assert!(!out.contains("abcdef"), "{out}");
        assert!(!out.contains("ghijkl"), "{out}");
        let parsed: serde_json::Value = serde_json::from_str(&out).expect("redacted JSON must parse");
        assert!(parsed["password"].as_str().unwrap().starts_with("__SBM_SECRET_1_"));
        assert_eq!(r.restore_in(&out), json_payload);
    }

    #[test]
    fn custom_rule_named_secret_is_not_filtered_by_builtin_heuristics() {
        let mut r = Redactor::new(&Settings {
            enabled: true,
            allow: Vec::new(),
            handles: Vec::new(),
            off: vec!["secret".into()],
            custom: vec![Rule {
                pattern: r"password:\s*(string)".into(),
                group: Some(1),
                name: Some("secret".into()),
                enabled: None,
            }],
        })
        .unwrap();
        let out = r.redact("password: string");
        assert!(out.starts_with("password: __SBM_SECRET_1_"), "{out}");
    }

    #[test]
    fn short_hidden_values_do_not_corrupt_unrelated_words() {
        let mut r = redactor();
        // 1-char URL password is hidden inside the URL but must not rewrite every 'a'.
        let url_out = r.redact("http://user:a@localhost");
        assert!(url_out.starts_with("http://user:__SBM_URL_PASSWORD_1_"), "{url_out}");
        assert_eq!(r.redact("a cat sat"), "a cat sat");

        // Multi-byte UTF-8 length uses characters, not bytes: 2 CJK chars (6 bytes)
        // must not bypass the 4-char global re-match floor.
        let cjk_out = r.redact("http://user:密码@localhost");
        assert!(!cjk_out.contains("密码"), "{cjk_out}");
        assert_eq!(r.redact("输入密码即可"), "输入密码即可");

        // 7-char URL password re-matches as a standalone token but not inside
        // longer identifiers (including `_`-joined ones).
        let pg_out = r.redact("postgres://app:hunter2@db/main");
        assert!(!pg_out.contains("hunter2"), "{pg_out}");
        let standalone = r.redact("use hunter2 here");
        assert!(!standalone.contains("hunter2"), "{standalone}");
        assert_eq!(
            r.redact("release hunter2027, myhunter2var, my_hunter2_var, hunter2_mode"),
            "release hunter2027, myhunter2var, my_hunter2_var, hunter2_mode"
        );
    }
}
