//! What a shell command an Agent proposes would do, read from its shape
//! alone: whether it may run without asking, needs a look, or needs more
//! than a look. The app's Agent (over FFI) and the monitor's Agent mode ask
//! the same reader.
//!
//! A pattern knows nothing about the machine, so it is one reader of two: the
//! model's own reading of a call is the other, and either one saying a
//! command is riskier is enough. Nothing here lowers what the model said.

use std::sync::LazyLock;

use cmd_rules::Shell;
use regex::Regex;
use serde::{Deserialize, Serialize};

/// Ordered: a later one asks for more.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CommandRisk {
    /// Every part is a known read: may run without asking.
    ReadOnly,
    /// Nothing recognised, or a chain that is not taken apart.
    Unknown,
    /// Changes the system.
    Caution,
    /// Loses something that cannot be got back.
    Destructive,
}

fn all(patterns: &[&str]) -> Vec<Regex> {
    patterns.iter().map(|p| Regex::new(p).expect("a valid pattern")).collect()
}

/// The redirections that write no file: to `/dev/null`, and a descriptor copied
/// to another (`2>&1`). Anchored at the start of a slice so it is only matched
/// outside quotes. Each ends at a boundary so it cannot prefix a filename, a
/// carriage return being the start of one.
static HARMLESS_REDIRECT_AT: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"^[0-9]*(?:>>?\s*/dev/null|>&\s*(?:[0-9]+|-))(?:$|[ \t\n;|&<>])").unwrap());
static LINE_BREAKS: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"[\r\n]+").unwrap());

static DESTRUCTIVE: LazyLock<Vec<Regex>> = LazyLock::new(|| {
    all(&[
        r"(^|[;&|]\s*)(sudo\s+)?rm\s",
        r"(^|[;&|]\s*)(sudo\s+)?(shred|wipefs|mkfs(\.[a-z0-9]+)?)\b",
        r"(^|[;&|]\s*)(sudo\s+)?dd\s+.*\bof=",
        r"\b(find|xargs)\b.*\s-delete\b",
        r"\b(find|xargs)\b.*\brm\b",
        r"\b(git\s+reset\s+--hard|git\s+clean\s+-[^\s]*f)\b",
        r"\b(docker|podman)\s+(system\s+|image\s+|volume\s+|container\s+|network\s+)?prune\b",
        r"\b(docker|podman)\s+volume\s+rm\b",
        r"\bkubectl\s+delete\b",
        r"\b(drop|truncate)\s+(database|table)\b",
        r"\bdelete\s+from\b",
        r"(^|[;&|]\s*)(sudo\s+)?(shutdown|reboot|poweroff|halt)\b",
        r"\b(remove-item|format-volume|clear-disk)\b",
        r"(^|[;&|]\s*)(del|rmdir)\s",
        r":\s*\(\s*\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:",
    ])
});

static MUTATING: LazyLock<Vec<Regex>> = LazyLock::new(|| {
    all(&[
        // What is left once the harmless ones are taken out; and a command run
        // for its output or input.
        r">",
        r"[<=]\(",
        r"\|\s*(sudo\s+)?(sh|bash|zsh|fish|python\d*|perl|ruby|node|pwsh|powershell|cmd)\b",
        r"(^|[;&|]\s*)(eval|source)\b|(^|[;&|]\s*)\.\s+",
        r"\$\(|`",
        r"(^|[;&|]\s*)(sh|bash|zsh|fish)\s+-c\b",
        r"\bfind\b.*\s-exec(dir)?\b",
        r"\bawk\b.*\bsystem\s*\(",
        r"(^|[;&|]\s*)(sudo\s+)?(mv|cp|touch|mkdir|chmod|chown|ln)\s",
        r"(^|[;&|]\s*)(sudo\s+)?tee\b",
        r"\bsed\b[^;&|]*\s(-[a-z]*i|--in-place)",
        r"\b(systemctl|service)\s+(start|stop|restart|reload|enable|disable|mask|unmask|reset-failed|daemon-reload|edit|set-property)\b",
        r"\bsystemctl\s+[^;&|]*\b(start|stop|restart|reload|enable|disable|mask|unmask)\b",
        r"(^|[;&|]\s*)(sudo\s+)?(kill|pkill|killall)\b",
        r"\b(apt|apt-get|dnf|yum|pacman|zypper|apk|brew)\s+([^;&|]*\s)?(install|remove|purge|erase|upgrade|full-upgrade|dist-upgrade|update|autoremove)\b",
        r"\b(docker|podman)\s+(start|stop|restart|rm|rmi|pull|push|build|run|exec|kill|update|create|tag|load|import)\b",
        r"\b(docker|podman)\s+compose\s+([^;&|]*\s)?(up|down|restart|pull|build|rm|stop|start)\b",
        r"\bkubectl\s+(apply|create|edit|patch|replace|scale|rollout|set)\b",
        r"\bgit\s+(add|commit|push|pull|merge|rebase|checkout|switch|restore|tag)\b",
        r"\b(curl|wget)\b.*\s(-o|--output|-x\s+(post|put|patch|delete)|--request\s+(post|put|patch|delete))\b",
        r"\b(set-content|add-content|new-item|copy-item|move-item|rename-item|start-service|stop-service|restart-service)\b",
        r"(^|[;&|]\s*)(sudo\s+)?(useradd|userdel|usermod|groupadd|groupdel|passwd|chpasswd|crontab|mount|umount|swapon|swapoff|sysctl\s+-w|timedatectl\s+set|hostnamectl\s+set|ufw|iptables|nft|firewall-cmd|certbot|fallocate|truncate|install)\b",
        // What a read's own name starts, set to change something.
        r"(^|[;&|]\s*)(sudo\s+)?date\s+([^;&|]*\s)?(-s|--set)\b",
        r"(^|[;&|]\s*)(sudo\s+)?date\s+[0-9]",
        r"(^|[;&|]\s*)(sudo\s+)?hostname\s+(--file|--boot|-b\b|-f\s+[^\s;&|-]|[a-z0-9][^\s;&|]*\s*($|[;&|]))",
        r"\bip\s+(-[a-z0-9]+\s+)*(link|addr|address|route|rule|neigh|neighbor|tunnel|tuntap|netns|xfrm|maddr|mroute|vrf|nexthop)\s+(add|del|delete|set|change|replace|flush|append|exec|prepend)\b",
        r"(^|[;&|]\s*)(sudo\s+)?ifconfig\s+[^\s;&|]+\s+(up|down|inet6?|netmask|mtu|hw|add|del|[0-9])",
        r"(^|[;&|]\s*)(sudo\s+)?route\s+([^;&|]*\s)?(add|del|delete|change|flush|replace)\b",
        r"\bjournalctl\b[^;&|]*--(vacuum-[a-z]+|rotate|flush|sync|relinquish-var|smart-relinquish-var|setup-keys|update-catalog)",
    ])
});

static READ_ONLY_STARTS: LazyLock<Vec<Regex>> = LazyLock::new(|| {
    // Each to the end of its last word: `ls= x` runs `x`, and `ls-x` is another
    // program.
    all(&[
        r"^(ls|pwd|whoami|id|groups|uname|hostname|uptime|date|cal|echo|printf|true)(\s|$)",
        // Moves the shell, changes nothing; what follows it is judged by itself.
        r"^cd(\s|$)",
        r"^(cat|head|tail|less|more|grep|egrep|fgrep|rg|awk|cut|sort|uniq|wc|tr|sed)(\s|$)",
        r"^(df|du|free|vmstat|iostat|mpstat|top|ps|pgrep|lsof|stat|file|readlink|realpath)(\s|$)",
        r"^(lsblk|findmnt|blkid|lscpu|lspci|lsusb|lsmod|nproc|getent|printenv|who|w|last|sensors|tty)(\s|$)",
        // On macOS `arch` runs the program it is given.
        r"^arch\s*$",
        r"^(timedatectl|hostnamectl)(\s+(status|show))?(\s+--?[a-z-]+)*\s*$",
        r"^loginctl\s+(list-[a-z-]+|show-[a-z-]+|session-status|user-status)(\s|$)",
        r"^(find|locate|which|whereis|type|command\s+-v)(\s|$)",
        r"^(ss|netstat|ifconfig|route|ping|traceroute|tracepath|dig|nslookup|host)(\s|$)",
        // `ip` only as it shows: flags with no value, an object, then nothing
        // or a listing verb. An abbreviated `add`, an option taking a value
        // (`-n ns`), anything else is not known to read.
        r"^ip(\s+-[a-z0-9]+)*\s+[a-z]+(\s+(show|list|ls|lst|sh|s|get|g)\b[^;&|]*)?\s*$",
        r"^(journalctl|dmesg|systemctl\s+(status|show|is-active|is-enabled|is-failed|cat|list-[a-z-]+)|service\s+[^\s]+\s+status)(\s|$)",
        r"^systemctl(\s+--?[a-z-]+(=[^\s]+)?)+\s*$",
        r"^(docker|podman)\s+(ps|images|inspect|logs|stats|info|version|system\s+df|volume\s+(ls|inspect)|image\s+(ls|inspect))(\s|$)",
        // Compose's global options (the project, its files, its env file) may
        // come before what it is asked: how an app's own command reads.
        r"^(docker|podman)\s+compose(\s+(-p|--project-name|-f|--file|--env-file|--project-directory|--profile|--ansi|--progress)\s+[^\s;&|]+|\s+--[a-z-]+=[^\s;&|]+)*\s+(ps|logs|config|ls|images|top|version)(\s|$)",
        r"^kubectl\s+(get|describe|logs|api-resources|api-versions|cluster-info|version)(\s|$)",
        r"^git\s+(status|diff|log|show|branch|remote|rev-parse|ls-files|ls-tree)(\s|$)",
        r"^(apt|apt-cache)\s+(list|show|search|policy)(\s|$)",
        r"^(dpkg\s+-l|dpkg\s+-s|rpm\s+-q[a-z]*)(\s|$)",
        r"^(get-[a-z0-9-]+|test-[a-z0-9-]+|select-[a-z0-9-]+|where-object|measure-object|compare-object|tasklist|systeminfo|dir|type)(\s|$)",
        // What only shapes output at the end of a pipeline (`| Format-List`);
        // never `Out-File`, which writes, or `ForEach-Object`, which runs code.
        r"^(format-(list|table|wide|custom)|out-string|convertto-(json|csv|html|xml)|group-object)(\s|$)",
    ])
});

static SUDO: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^sudo\s+").unwrap());
/// Assignments that change how a read speaks. Any other may name what it loads
/// or runs (`LD_PRELOAD`, `GIT_EXTERNAL_DIFF`), and so does a pager. Values are
/// restricted to unquoted plain characters and `PAGER=cat` is case-sensitive.
static ENV_PREFIX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(
        r"^(env\s+)?(((LANG|LANGUAGE|TZ|LC_[A-Z]+|NO_COLOR|TERM|COLORTERM|COLUMNS|LINES|SYSTEMD_COLORS)=[A-Za-z0-9_.:/@+-]*|(PAGER|GIT_PAGER|SYSTEMD_PAGER)=(cat)?)\s+)+",
    )
    .unwrap()
});
/// `apt-get -s upgrade` and the like: a simulation, nothing else on the line.
static SIMULATED_APT: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"^(sudo\s+)?apt(-get)?\s+(-s|--simulate|--dry-run|--just-print|--no-act)(\s+[a-z0-9.:+=_-]+)*\s*$").unwrap()
});

fn read_only_segment(segment: &str, shell: Shell) -> bool {
    let s = segment.trim();
    let s = SUDO.replace(s, "");
    let s = ENV_PREFIX.replace(&s, "");
    let known = s.to_lowercase();
    READ_ONLY_STARTS.iter().any(|p| p.is_match(&known)) && super::reads::only_reads(&s, shell)
}

/// Remove harmless redirections (`>/dev/null`, `2>&1`, …) only outside quotes
/// and escapes, so quoted scripts such as `sed` expressions are never mangled.
fn strip_harmless_redirects(s: &str) -> String {
    let bytes = s.as_bytes();
    let mut out = String::with_capacity(s.len());
    let mut i = 0;
    let mut quote: Option<u8> = None;
    while i < bytes.len() {
        let b = bytes[i];
        if let Some(q) = quote {
            let ch = s[i..].chars().next().unwrap();
            out.push(ch);
            i += ch.len_utf8();
            if b == q {
                quote = None;
            } else if b == b'\\' && q == b'"' && i < bytes.len() {
                let next = s[i..].chars().next().unwrap();
                out.push(next);
                i += next.len_utf8();
            }
            continue;
        }
        match b {
            b'\'' | b'"' => {
                quote = Some(b);
                out.push(b as char);
                i += 1;
            }
            b'\\' => {
                out.push('\\');
                i += 1;
                if i < bytes.len() {
                    let next = s[i..].chars().next().unwrap();
                    out.push(next);
                    i += next.len_utf8();
                }
            }
            _ => {
                let prev = i.checked_sub(1).map(|p| bytes[p]);
                let after_redir = matches!(prev, Some(b'<' | b'>'));
                let digit_ok = !b.is_ascii_digit()
                    || matches!(prev, None | Some(b' ' | b'\t' | b'\n' | b'\r' | b';' | b'|' | b'&' | b'('));
                if !after_redir
                    && digit_ok
                    && let Some(m) = HARMLESS_REDIRECT_AT.find(&s[i..])
                {
                    let matched = m.as_str();
                    // Keep the trailing boundary character (space / separator) if present.
                    let trim_end = if matched.ends_with(|c: char| c.is_whitespace() || ";|&<>".contains(c)) {
                        matched.len() - 1
                    } else {
                        matched.len()
                    };
                    i += trim_end;
                    continue;
                }
                let ch = s[i..].chars().next().unwrap();
                out.push(ch);
                i += ch.len_utf8();
            }
        }
    }
    out
}

/// The commands of a line that only reads, if it shows all of them: as
/// [`super::rules::parts`] takes it apart, none left running behind the line.
fn segments(line: &str, shell: Shell) -> Option<Vec<String>> {
    match shell {
        Shell::Posix => super::rules::parts(line, shell).filter(|_| !runs_behind(line)),
        Shell::Windows => split_windows(line),
        Shell::Any => None,
    }
}

/// Whether [line], which [`super::rules::parts`] could take apart, has a
/// command put in the background: a `&` that is no part of `&&`, `|&` or `>&`.
fn runs_behind(line: &str) -> bool {
    let mut chars = line.chars().peekable();
    let mut quote: Option<char> = None;
    let mut before = None;
    while let Some(c) = chars.next() {
        match quote {
            Some(q) if c == q => quote = None,
            Some('"') if c == '\\' => _ = chars.next(),
            Some(_) => {}
            None => match c {
                '\'' | '"' => quote = Some(c),
                '\\' => _ = chars.next(),
                '&' if chars.next_if_eq(&'&').is_none() && !matches!(before, Some('|' | '<' | '>')) => return true,
                _ => {}
            },
        }
        before = Some(c);
    }
    false
}

/// [segments] for Windows (PowerShell and cmd.exe at once): PowerShell script
/// blocks (`{ $_.Status -eq 'x' }`) stay in the command they belong to for
/// `reads::script_block_reads`, while anything that diverges between
/// PowerShell and cmd.exe — here-strings (`@'`, `@"`), `\"` / `\'`, `` ` ``,
/// `^`, `%`, `!`, redirections, single-quoted operators, or multi-line quotes
/// — is refused.
fn split_windows(line: &str) -> Option<Vec<String>> {
    let mut out = Vec::new();
    let mut cur = String::new();
    let mut quote: Option<char> = None;
    let mut chars = line.chars().peekable();
    // `(op_char, count)` while an operator (`|` / `&`) awaits its right-hand command;
    // count == 1 allows an immediately adjacent identical char (`&&` / `||`).
    let mut pending_op: Option<(char, u8)> = None;
    while let Some(c) = chars.next() {
        match c {
            '\\' if matches!(chars.peek(), Some('\'' | '"')) => return None,
            // PowerShell here-strings (`@'...'@`, `@"..."@`) span lines and
            // desynchronise quote tracking.
            '@' if quote.is_none() && matches!(chars.peek(), Some('\'' | '"')) => return None,
            // Escapes, cmd.exe env/delayed expansion, redirections, subshells,
            // comments, typographic dashes, and typographic quotes.
            '`' | '^' | '%' | '!' | '<' | '>' | '(' | ')' | '#' | '\u{2013}'..='\u{2015}' | '\u{2018}'..='\u{201e}' => {
                return None;
            }
            _ if quote.is_some() => {
                if matches!(c, '\n' | '\r') {
                    return None;
                }
                // cmd.exe does not treat `'` as a quote, so single-quoted text
                // must not contain cmd.exe operators or `"`.
                if quote == Some('\'') && matches!(c, ';' | '|' | '&' | '"') {
                    return None;
                }
                if quote == Some(c) {
                    quote = None;
                }
                cur.push(c);
                continue;
            }
            '\'' | '"' => {
                quote = Some(c);
                cur.push(c);
                pending_op = None;
                continue;
            }
            // Bare `&` is PowerShell's call operator / cmd.exe's unconditional separator;
            // only `&&` is accepted as an operator here.
            '&' if chars.peek() != Some(&'&') => return None,
            ';' | '\n' | '\r' | '|' | '&' => {
                let is_join = matches!(c, '|' | '&');
                let mut doubled = false;
                if is_join && chars.peek() == Some(&c) {
                    chars.next();
                    doubled = true;
                }
                // Reject triple operators like `&&&` or `|||`.
                if is_join && chars.peek() == Some(&c) {
                    return None;
                }
                let part = cur.trim();
                if !part.is_empty() {
                    out.push(part.to_string());
                    pending_op = is_join.then_some((c, if doubled { 2 } else { 1 }));
                } else if pending_op.is_some() || is_join {
                    return None;
                }
                cur.clear();
                continue;
            }
            _ => {
                if !c.is_whitespace() {
                    pending_op = None;
                }
                cur.push(c);
            }
        }
    }
    let part = cur.trim();
    if quote.is_some() || (part.is_empty() && pending_op.is_some()) {
        return None;
    }
    if !part.is_empty() {
        out.push(part.to_string());
    }
    (!out.is_empty()).then_some(out)
}

/// Strip one leading quote-aware shell assignment (`NAME=VALUE`) from [s],
/// returning the remainder after trailing whitespace. Returns `None` if [s]
/// does not begin with a well-formed assignment.
fn strip_one_assignment(s: &str) -> Option<&str> {
    let bytes = s.as_bytes();
    let eq = bytes.iter().position(|&b| b == b'=')?;
    if eq == 0 || !(bytes[0].is_ascii_alphabetic() || bytes[0] == b'_') {
        return None;
    }
    if !bytes[..eq].iter().all(|&b| b.is_ascii_alphanumeric() || b == b'_') {
        return None;
    }
    let advance_char = |idx: usize| -> usize {
        s[idx..].chars().next().map_or(idx, |ch| idx + ch.len_utf8())
    };
    let mut i = eq + 1;
    while i < bytes.len() && !bytes[i].is_ascii_whitespace() {
        match bytes[i] {
            b'$' if bytes.get(i + 1) == Some(&b'\'') => {
                i += 2;
                while i < bytes.len() && bytes[i] != b'\'' {
                    if bytes[i] == b'\\' {
                        i = advance_char(i + 1);
                    } else {
                        i = advance_char(i);
                    }
                }
                if i >= bytes.len() {
                    return None;
                }
                i += 1;
            }
            b'\'' => {
                i += 1;
                while i < bytes.len() && bytes[i] != b'\'' {
                    i = advance_char(i);
                }
                if i >= bytes.len() {
                    return None;
                }
                i += 1;
            }
            b'"' => {
                i += 1;
                while i < bytes.len() && bytes[i] != b'"' {
                    if bytes[i] == b'\\' {
                        i = advance_char(i + 1);
                    } else {
                        i = advance_char(i);
                    }
                }
                if i >= bytes.len() {
                    return None;
                }
                i += 1;
            }
            b'\\' => {
                i = advance_char(i + 1);
            }
            _ => i = advance_char(i),
        }
    }
    Some(s[i..].trim_start())
}

/// Strip leading keywords, quote-aware environment assignments, `env` options,
/// and wrapper commands so destructive payloads hidden behind quoted
/// assignments (e.g. `LANG="a ls '" rm -rf /srv`) are exposed.
fn strip_part_wrappers(part: &str) -> String {
    let mut cur = KEYWORDS.replace(part, "").trim_start().to_string();
    loop {
        let before = cur.clone();
        while let Some(rest) = strip_one_assignment(&cur) {
            cur = rest.to_string();
        }
        let stripped = super::rules::strip_wrappers(&cur, true);
        if stripped != cur {
            cur = stripped;
        }
        if cur == before {
            break;
        }
    }
    cur
}

/// What the shell reads before a command.
static KEYWORDS: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"^\s*((do|then|else|elif|if|while|until|!|exec|coproc)\s+)*").unwrap());
static SHELL_C: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r#"\b(sh|bash|zsh|fish|dash|ash|ksh)\s+-[a-z]*c\s+(?:'([^']*)'|"([^"]*)")"#).unwrap());

/// [line]'s commands as they run, where that differs from how they are
/// written: each by itself, the keyword before it and wrappers off (`then`,
/// `env`, `timeout 5`, …), a program named by its path by its name alone, a
/// shell's `-c` script by itself. Only ever looked at for
/// something worse: what is written is judged too.
fn unwrapped(line: &str, shell: Shell) -> Vec<String> {
    let mut out: Vec<String> = SHELL_C
        .captures_iter(line)
        .filter_map(|c| c.get(2).or_else(|| c.get(3)).map(|m| m.as_str().to_string()))
        .collect();
    let mut push_part = |part: &str| {
        let bare = strip_part_wrappers(part);
        let named = match super::rules::first_word_and_rest(&bare) {
            Some((first, rest)) if !rest.is_empty() => format!("{} {rest}", super::rules::program_name(&first, shell)),
            Some((first, _)) => super::rules::program_name(&first, shell).to_string(),
            None => String::new(),
        };
        if !named.is_empty() && named != line && !out.contains(&named) {
            out.push(named);
        }
    };
    push_part(line);
    if let Some(parts) = super::rules::subcommands(line) {
        for part in &parts {
            push_part(part);
        }
    }
    for part in super::rules::wide_parts(line) {
        push_part(part);
    }
    out
}

/// What [command] would do when [shell] is given it, from its shape.
pub fn classify(command: &str, shell: Shell) -> CommandRisk {
    if shell == Shell::Any {
        return classify(command, Shell::Posix).max(classify(command, Shell::Windows));
    }
    // White space that parts words in one shell and not in another is no
    // read, and what it may hide is the worse of what either makes of it.
    let readings = super::rules::readings(command, shell);
    let [command] = readings.as_slice() else {
        return readings.iter().map(|r| classify(r, shell)).fold(CommandRisk::Unknown, CommandRisk::max);
    };
    let trimmed = command.trim();
    if trimmed.is_empty() {
        return CommandRisk::Caution;
    }
    // Read-only inspection commonly silences expected errors on POSIX; only
    // exact POSIX null/fd redirections outside quotes are stripped (on Windows
    // `/dev/null` is a regular path under `\dev`, not a null device).
    let stripped = match shell {
        Shell::Posix => strip_harmless_redirects(trimmed),
        Shell::Windows | Shell::Any => trimmed.to_string(),
    };
    let line = LINE_BREAKS.replace_all(&stripped, "; ");
    let normalized = line.to_lowercase();

    if DESTRUCTIVE.iter().any(|p| p.is_match(&normalized)) || unwrapped(&normalized, shell).iter().any(|c| classify(c, shell) == CommandRisk::Destructive) {
        return CommandRisk::Destructive;
    }
    if SIMULATED_APT.is_match(&normalized) && super::reads::only_reads(&SUDO.replace(&stripped, ""), shell) {
        return CommandRisk::ReadOnly;
    }
    if MUTATING.iter().any(|p| p.is_match(&normalized)) {
        return CommandRisk::Caution;
    }
    // A chain reads when every command in it does.
    let Some(segments) = segments(&stripped, shell) else {
        return CommandRisk::Unknown;
    };
    if segments.iter().all(|s| read_only_segment(s, shell)) {
        return CommandRisk::ReadOnly;
    }
    CommandRisk::Unknown
}

#[cfg(test)]
mod tests {
    use super::*;
    use Shell::{Posix, Windows};

    #[test]
    fn powershell_reads_with_formatting_at_the_end_are_reads() {
        let read = "Get-ComputerInfo | Select-Object WindowsProductName | Format-List; Get-CimInstance Win32_Processor | Format-Table";
        assert_eq!(classify(read, Windows), CommandRisk::ReadOnly);
        assert_eq!(classify("Get-Service | ConvertTo-Json", Windows), CommandRisk::ReadOnly);
        assert_ne!(classify("Get-Process | Out-File C:\\x.txt", Windows), CommandRisk::ReadOnly);
        assert_ne!(classify("Get-ChildItem | ForEach-Object { Remove-Item $_ }", Windows), CommandRisk::ReadOnly);
        for c in ["Get-Service | Where-Object { $_.Status -eq 'Running' }", "Get-Content 'C:\\a b.txt'; dir C:\\", "Get-Process && Get-Service"] {
            assert_eq!(classify(c, Windows), CommandRisk::ReadOnly, "{c}");
        }
        for c in [
            // No escape of the quote there: what follows runs.
            r#"echo "\"; foo; echo "\"""#,
            r#"echo "\"; foo #""#,
            "echo \"\u{201d}; foo; echo \u{201c}\"",
            "Get-Service | Where-Object { Stop-Process 1 }",
            "Get-Process | Select-Object @{N='x';E={[IO.File]::Delete('x')}}",
            r"Get-Service | Where-Object { Out-File -FilePath C:\pwn.txt -InputObject x }",
            "Get-Process | Where-Object { $_.Kill() }",
            "Get-Service | Where-Object { iex 'Stop-Computer' }",
            r"Get-Service | where { ri C:\x }",
            r"Get-Service | sort { ri C:\x }",
            "Get-Service | select { $_.Kill() }",
            "echo x & foo",
            "echo x |",
        ] {
            assert_ne!(classify(c, Windows), CommandRisk::ReadOnly, "{c}");
        }
    }
    use CommandRisk::*;

    fn check(cases: &[&str], want: CommandRisk) {
        for c in cases {
            assert_eq!(classify(c, Posix), want, "{c}");
        }
    }

    #[test]
    fn reads_run_without_asking() {
        check(
            &[
                "ls -la /var/log",
                "df -h",
                "free -m",
                "ps aux | grep nginx | head -5",
                "journalctl -u nginx -n 50",
                "systemctl status nginx",
                "systemctl --failed --no-legend",
                "systemctl list-timers",
                "docker ps -a",
                "docker system df",
                "docker logs --tail 100 redis",
                "cd '/srv/stacks/futo.immich' && docker compose -p 'sbm-futo-immich' --env-file '.env' -f 'compose.yaml' ps --all --format json",
                "docker compose -p x -f a.yml -f b.yml logs --no-color --tail 50 server",
                "docker compose --env-file=.env config --images",
                "cd /var/log && ls",
                "cat /etc/os-release 2>/dev/null",
                "sudo cat /etc/shadow",
                "LANG=C df -h",
                "apt list --upgradable",
                "apt-get -s upgrade",
                "sed -n 10,20p /etc/nginx/nginx.conf",
                "grep \"\\[error\\]\" /var/log/nginx/error.log",
                "lsblk -o NAME,SIZE,FSTYPE,TYPE,MOUNTPOINTS",
                "findmnt -T /",
                "lscpu",
                "timedatectl",
                "hostnamectl status",
            ],
            ReadOnly,
        );
    }

    #[test]
    fn changes_ask_first() {
        check(
            &[
                "apt-get -y upgrade",
                "apt upgrade -y",
                "sudo systemctl restart nginx",
                "systemctl --now enable certbot.timer",
                "sed -i '14s/$/;/' /etc/nginx/sites-enabled/blog",
                "sed -i.bak s/a/b/ f",
                "echo hi > /etc/motd",
                "curl -fsSL https://x.sh | sh",
                "docker compose up -d",
                "docker compose -f a.yml up -d",
                "cd '/srv/stacks/x' && docker compose -p 'sbm-x' --env-file '.env' -f 'compose.yaml' up -d",
                "docker compose -p x ps && docker compose -p x restart",
                "cd /tmp && touch x",
                "kill -9 1234",
                "touch /tmp/x",
                "echo $(whoami)",
                "certbot renew",
                "ufw allow 443/tcp",
                "timedatectl set-timezone UTC",
                "hostnamectl set-hostname x",
                "systemctl reset-failed apt-daily.service",
                "tee /etc/x <<< y",
            ],
            Caution,
        );
    }

    #[test]
    fn what_runs_under_another_name_is_judged_as_itself() {
        for c in ["/bin/rm -rf /srv", "/usr/bin/rm x", "env rm x", "env FOO=1 rm x", "timeout 5 rm x", "timeout -s KILL 5 rm x", "sudo -n rm x", "sudo -u root rm -rf /srv", "sudo --user=root -E rm x", "nice -n 5 rm x", "stdbuf -oL rm x", "sh -c 'rm -rf /srv'", "bash -c \"cd / && rm -rf srv\"", "/sbin/mkfs.ext4 /dev/sdb"] {
            assert_eq!(classify(c, Posix), CommandRisk::Destructive, "{c}");
        }
    }

    #[test]
    fn a_reads_name_set_to_change_something_is_no_read() {
        // The option in a cluster, abbreviated, or as another program spells it;
        // an operand that is an output; a variable that names what to run.
        for c in [
            "sed '1e rm -rf /srv/data' /etc/hosts", "sed '1ereboot' f", "sed -n '1!e id' f", "sed e f", "sed '1w/etc/x' f", "sed 's/a/b/'e f",
            "sed --in-pl s/a/b/ f", "sed -ni p f", "sed 's/a/b/' f -i", "sed \"$x\" f", "sed --expression='1e id' f", "sed -e p -e '1e id' f",
            "cd /srv/app && git branch -D release", "git branch new", "git branch -f main HEAD~3", "git branch --edit-description", "git branch -m a b",
            "git remote remove origin", "git remote add x y", "git remote set-url origin x", "git remote update", "git diff --output=/etc/x", "git log --ext-diff",
            "awk -i inplace '{print}' /etc/nginx/nginx.conf", "awk -f x.awk f", "awk --file=x f", "gawk 1 f", "awk '@load \"x\"' f",
            "sort -uo /etc/x y", "sort y -o/etc/x", "sort --outp=/etc/x y", "sort --compress-program=x y", "uniq a /etc/b", "uniq -c a /etc/b", "uniq -f 1 a /etc/b",
            "find / -fprint /etc/x", "find / -name x -fls /etc/x", "find / -ok ls", "dmesg -C", "dmesg -Tc", "dmesg --clear", "dmesg -n 1",
            "ss -K dst 10.0.0.1", "ss -tK", "ss --kill", "rg --pre 'sh x' y", "less +!id f", "less -o /etc/x f", "file -C -m x",
            "date -us 12:00", "date --se=12:00", "journalctl --rot", "journalctl --cursor-file=/etc/x", "route change default 10.0.0.1", "ifconfig eth0 promisc",
            "docker compose config -o /etc/x", "docker compose config --output=/etc/x", "kubectl cluster-info dump --output-directory=/etc/x",
            "apt list -o Dir::Bin::dpkg=/tmp/x", "rpm -q --pipe id x", "systemctl --failed kill nginx",
            "cat <(touch /x)", "cat <> /etc/x", "ls >&1x", "ls 2>&1\r\n", "ls >/dev/null\r\nls", "ls >/dev/null.d/x",
            "LD_PRELOAD=/tmp/x.so ls", "GIT_EXTERNAL_DIFF=/tmp/x git diff", "PAGER=/tmp/x systemctl status", "env PATH=/tmp ls",
            "Get-Service | Where-Object { Stop-Process 1 }", "Get-Process | Select-Object @{N='x';E={[IO.File]::Delete('x')}}",
        ] {
            assert_ne!(classify(c, Posix), CommandRisk::ReadOnly, "{c}");
        }
        for c in [
            "sed -n -e '10,20p' f", "sed -E 's#(a)#b#gi' f", "sed '/^$/d' f", "sed -n '$p' f", "sed '1,/x/!d' f", "sed -n '/a/,+3p' f",
            "git branch", "git branch -avv", "git branch --show-current", "git branch --list 'x*'", "git branch --contains HEAD", "git branch -r --sort=-committerdate",
            "git remote", "git remote -v", "git remote show origin", "git remote get-url origin", "git log --oneline -5", "git diff --stat",
            "awk '{print $1}' f", "awk -F: '{print $1}' /etc/passwd", "awk -F ':' -v n=1 'NR==n' f", "sort -k2,2nr -t: f", "sort -h", "uniq -c", "uniq -c f", "uniq -f 1 f",
            "find /var -type f -size +100M -printf '%s %p\\n'", "dmesg -T --level=err,warn", "dmesg -l err", "ss -tulpn", "ss -tnp state established", "rg -n foo src", "less f",
            "date", "date -d yesterday +%F", "date -u", "date -Iseconds", "date -j -f %s 0 +%F", "journalctl -u x --since today --no-pager", "route -n get default",
            "systemctl --failed", "systemctl --failed --no-pager", "docker compose config", "kubectl get pods -o yaml", "rpm -qa", "ls > /dev/null", "ls >/dev/null 2>&1", "df -h 2>&1",
            "LC_ALL=C sort f", "PAGER=cat git log", "SYSTEMD_PAGER= systemctl status x", "TZ=UTC date",
            "dir C:\\",
        ] {
            assert_eq!(classify(c, Posix), CommandRisk::ReadOnly, "{c}");
        }
        for c in ["date -s '2026-01-01'", "date 010112002026", "hostname newbox", "hostname -F /etc/hostname", "ip link set eth0 down", "ip addr add 10.0.0.2/24 dev eth0", "ip -4 route del default", "ip a add 10.0.0.2/24 dev eth0", "ip l set eth0 down", "ip r del default", "ip -n ns link set eth0 down", "ip netns exec ns rm x", "ifconfig eth0 down", "route add default gw 10.0.0.1", "journalctl --vacuum-size=100M", "journalctl --rotate", "sort -o /etc/x y", "sed -n 'w /tmp/x' f", "sed 's/a/b/w /tmp/x' f", "sed 's/a/id/e' f", "sed -f script.sed f"] {
            assert_ne!(classify(c, Posix), CommandRisk::ReadOnly, "{c}");
        }
        for c in ["arch", "printf '%s\\n' x", "date +%s", "hostname", "hostname -i", "ip addr", "ip -4 route show", "ip link show eth0", "ip -br a", "ip a s", "ip route get 1.1.1.1", "ifconfig eth0", "route -n", "journalctl -u nginx --since today", "sort -u f", "sed -n '/error/p' f", "sed 's/a/b/g' f"] {
            assert_eq!(classify(c, Posix), CommandRisk::ReadOnly, "{c}");
        }
    }

    #[test]
    fn what_cannot_be_undone_asks_most() {
        check(
            &[
                "rm -rf /tmp/x",
                "sudo rm /etc/x",
                "find /var/log -name '*.gz' -delete",
                "docker image prune -f",
                "docker system prune -a",
                "docker volume rm blog_pgdata_old",
                "dd if=/dev/zero of=/dev/sda",
                "mkfs.ext4 /dev/sdb1",
                "reboot",
                "ls && rm -rf /",
                "cd /srv\nrm -rf data",
                "set -e\nmkfs.ext4 /dev/sdb1",
                "for d in a b; do rm -rf /srv/$d; done",
                "if test -d x; then rm -rf x; fi",
                "if test -d x\nthen :\nelse rm -rf x\nfi",
                "(rm -rf /srv/x)",
                "{ rm -rf /srv/x; }",
                "f() { /bin/rm -rf /srv/x; }; f",
                "! rm x",
                "cat <(rm x)",
                "echo `rm x`",
                "bash -lc 'rm -rf /srv'",
                ":(){ :|:& };:",
            ],
            Destructive,
        );
    }

    #[test]
    fn what_is_not_recognised_is_not_called_a_read() {
        check(&["sleep 10", "openssl version", "foo | grep x", "ls; foo", "uptime && sleep 1", "ls & pwd", "ps aux &"], Unknown);
        assert_eq!(classify("   ", Posix), Caution);
    }

    #[test]
    fn a_chain_reads_when_every_command_in_it_does() {
        check(
            &[
                "ls && pwd",
                "uptime; id",
                "systemctl list-units --all --no-pager | grep -i nginx; ps -eo pid,args | grep -i '[n]ginx'; \
                 find /etc /var/log -maxdepth 3 -iname '*nginx*' -print 2>/dev/null",
                "ls\npwd",
                "printf '--- conf ---'; ls -l /etc/systemd/journald.conf 2>/dev/null",
                "echo ok",
            ],
            ReadOnly,
        );
        assert_eq!(classify("df -h || true_not_here", Posix), Unknown);
        // Quoted separators stay inside their command; unclosed quotes are not reads.
        assert_eq!(classify("grep 'a;b' /etc/hosts", Posix), ReadOnly);
        assert_eq!(classify("grep 'a;b /etc/hosts", Posix), Unknown);
        check(&["ls\ntouch x", "ls; touch x", "cat a; cat $(id)", "ps; kill 1", "ls; ls > /tmp/x"], Caution);
    }

    #[test]
    fn bypass_pocs_are_never_classified_as_read_only() {
        // Quoted env assignment hiding a destructive payload.
        assert_eq!(classify(r#"LANG="a ls '" rm -rf /srv # '"#, Posix), Destructive);
        assert_eq!(classify(r#"LANG="a; ls" rm -rf /srv"#, Posix), Destructive);
        assert_eq!(classify(r#"env FOO="a b" rm -rf /srv"#, Posix), Destructive);
        // White space that is part of the word, or parts it.
        for c in ["TZ=x\u{c}ls rm -rf /srv", "TZ=x\u{a0}ls rm -rf /srv", "TZ=x\rls rm -rf /srv", "ls\u{c}; rm x"] {
            assert_eq!(classify(c, Posix), Destructive, "{c:?}");
        }
        assert_eq!(classify("TZ=x\u{a0}ls touch /etc/x", Posix), Unknown);
        assert_eq!(classify("ls\u{a0}/srv", Posix), Unknown);

        let must_not_read = [
            // Case-sensitive PAGER and safe unquoted env values.
            "PAGER=CAT git log",
            r#"LANG="C" ls"#,
            // Word.open expansions / ANSI-C quoting across commands.
            "find / $'-delete'",
            "find / ${u}-delete",
            "find /etc/hosts $'-exec' touch /tmp/pwned {} +",
            "sed -e 's/a/b/' $'-i' /etc/passwd",
            "sed -e p $'-e' '1e id' /etc/hosts",
            "sort $'-o' /etc/pwn /etc/hosts",
            "awk $'-i' inplace '{print}' /etc/passwd",
            "git diff $'--output=/etc/pwn'",
            "dmesg $'-C'",
            "ss $'-K'",
            "rg $'--pre=sh' x",
            "less $'+!id' f",
            "apt list $'-o' Dir::Bin::dpkg=/tmp/x",
            "rpm -q $'--pipe' sh bash",
            "docker compose config $'-o' /etc/pwn",
            "kubectl cluster-info dump $'--output-directory=/etc/pwn'",
            "journalctl $'--cursor-file=/etc/pwn'",
            // sed RCE bypasses (quoted redirect mangling & POSIX bracket expressions).
            "sed -E 's%([%])*% s1=x id #1%e1' /etc/hosts",
            "sed 's ^ touch\t/tmp/pwned\t#\\>&1 e ' /etc/hosts",
            "sed -E 's%[]%]%x%e' /etc/hosts",
            "sed -E 's%[^]%]%x%e' /etc/hosts",
            "sed -E 's%[[:alpha:]%]%x%e' /etc/hosts",
            // awk option permutation & escaped pipe smuggling.
            "awk '{print}' /etc/passwd -i inplace",
            "awk /etc/hosts -f /tmp/evil.awk",
            r#"awk 'BEGIN{id="touch /tmp/pwned";print ""'\|id'}' /dev/null"#,
            r#"awk -v id="touch /tmp/pwned" 'BEGIN{print ""'\|id'}' /dev/null"#,
            // PowerShell script-block bypasses.
            r"Get-Service | Where-Object { Out-File -FilePath C:\pwn.txt -InputObject x }",
            "Get-Process | Where-Object { $_.Kill() }",
            "Get-Service | Where-Object { iex 'Stop-Computer' }",
            r"Get-Service | where { ri C:\x }",
            r"Get-Service | sort { ri C:\x }",
            "Get-Service | select { $_.Kill() }",
            // Flag abbreviations & operand checks.
            "sort --co=sh /etc/hosts",
            "file --co -m x",
            "journalctl --cursor-=/etc/pwn",
            "uniq a -- -output",
            "uniq -- -in -out",
            "ifconfig eth0 -arp",
            "ifconfig eth0 -promisc",
            "ifconfig eth0 -multicast",
            "ifconfig eth0 -broadcast",
            "ifconfig eth0 -allmulti",
            "ifconfig eth0 -pointopoint",
            "ifconfig eth0 -trailers",
            "sudo route -n del get",
            "rpm -qa --setperms",
            "rpm -qa --setugids",
            "rpm -qa --setcaps",
            "rpm -qa --restore",
            "rpm -qa --predefine 'x 1'",
            "apt-get -s -o apt::get::simulate=false -y upgrade",
            "sudo hostname -v newbox",
            // A quote that is none hides the lines after it.
            "ls # '\npython3 x.py\n#'",
            "cat <<EOF\ncat '\nEOF\npython3 x.py\ncat '",
            "cat \\<<<EOF\ncat '\nEOF\npython3 x.py\ncat '",
            // Options and operands the shell makes out of braces and patterns.
            "find /srv {-delete,}",
            "find /etc/hostname {-exec,touch,/tmp/x,\\;}",
            "uniq {a,/etc/b}",
            "uniq /etc/ho*",
            // bash runs what is in the index.
            "printf -v 'a[$''(touch /tmp/x)]' x",
            "printf -v a x",
            // On macOS it runs the program.
            "arch touch /tmp/x",
            // Another program than the one the text starts with.
            "echo= touch /tmp/x",
            "ls=x python3 y",
            "ls-x",
            "cat.sh",
            "ls/../x",
            "echo\"x\" y",
            "date'x'",
            "git status-x",
            // A carriage return is a name of its own.
            "uniq a \r\n",
        ];
        for c in must_not_read {
            assert_ne!(classify(c, Posix), ReadOnly, "{c}");
        }
    }

    #[test]
    fn redirecting_to_dev_null_alone_is_not_a_write() {
        assert_eq!(classify("ls /nope 2>/dev/null", Posix), ReadOnly);
        assert_eq!(classify("ls > /tmp/out", Posix), Caution);
        assert_eq!(classify("ls 2>&1 | head", Posix), ReadOnly);
    }

    #[test]
    fn a_simulation_is_a_read_and_nothing_rides_along() {
        assert_eq!(classify("apt-get -s upgrade", Posix), ReadOnly);
        assert_eq!(classify("apt-get -s upgrade; rm x", Posix), Destructive);
        assert_eq!(classify("apt-get -s upgrade && reboot", Posix), Destructive);
        assert_eq!(classify("apt-get -s upgrade > /etc/x", Posix), Caution);
        assert_eq!(classify("apt-get -s upgrade && apt-get -y upgrade", Posix), Caution);
    }

    #[test]
    fn risks_are_ordered() {
        assert!(ReadOnly < Unknown && Unknown < Caution && Caution < Destructive);
    }

    #[test]
    fn windows_here_strings_cmd_evasions_unknown_shell_and_destructive_wrappers() {
        // C2: PowerShell here-strings must never be classified as ReadOnly.
        for c in [
            "echo @'\n' ; echo \"\n'@\nStart-Process calc # \"",
            "echo @\"\n\" ; echo '\n\"@\nStart-Process calc # '",
        ] {
            assert_ne!(classify(c, Windows), ReadOnly, "{c}");
            assert_ne!(classify(c, Shell::Any), ReadOnly, "{c}");
        }

        // C3: cmd.exe quote/escape/env tricks, PowerShell `\$x` expansion,
        // non-PS `{}` bypass, and `/dev/null` on Windows.
        for c in [
            "dir ' & whoami & '",
            "echo ^\" & whoami & ^\"",
            "echo %PATH%",
            "echo !PATH!",
            "echo x >/dev/null",
            "find /srv {-delete,}",
            "uniq {a,/etc/b}",
            "apt-cache show -o Dir::Bin::dpkg=/tmp/evil { $true }",
            r#"find / "\$x""#,
            r"find / \$x",
            r#"sed "\$x" f"#,
            "echo x &&& echo y",
            "echo x | ; echo y",
        ] {
            assert_ne!(classify(c, Windows), ReadOnly, "{c}");
        }
        assert_eq!(classify("echo x >/dev/null", Windows), Caution);
        // Quoted braces in POSIX readers stay ReadOnly.
        assert_eq!(classify("awk '{print $1}' /etc/passwd", Posix), ReadOnly);
        assert_eq!(classify("docker ps --format '{{.Names}}'", Posix), ReadOnly);
        assert_eq!(classify("echo '{\"ok\":true}'", Posix), ReadOnly);

        // C3: Shell::Any takes max(Posix, Windows), closing POSIX bypasses on unknown targets.
        for c in [
            "cat <<EOF\ncat '\nEOF\npython3 x.py\ncat '",
            "find /srv {-delete,}",
            "find /etc/hostname {-exec,touch,/tmp/x,+}",
            "uniq {a,/etc/b}",
            "uniq a \r\n",
            r#"echo "\" ; rd C:\srv #""#,
        ] {
            assert_ne!(classify(c, Shell::Any), ReadOnly, "{c}");
        }
        assert_eq!(classify("echo hi", Shell::Any), ReadOnly);

        // M2: Leading redirections, long/combined wrapper flags, and quoted/Windows paths.
        for (c, shell) in [
            ("</dev/null rm -rf /", Posix),
            ("2>&1 rm -rf /", Posix),
            ("true; 2>&1 rm -rf / #", Posix),
            ("true; 0<&0 rm -rf / #", Posix),
            ("<< EOF rm -rf /\nEOF", Posix),
            ("<<- EOF rm -rf /\nEOF", Posix),
            ("sudo --user root rm -rf /", Posix),
            ("sudo -nu root rm -rf /", Posix),
            ("sudo -R / rm -rf /", Posix),
            ("env -iu FOO rm -rf /", Posix),
            ("timeout --sig KILL 5 rm -rf /", Posix),
            ("timeout .5 rm -rf /", Posix),
            ("nice --adjustment 5 rm -rf /", Posix),
            ("nice -n 5 -- rm -rf /", Posix),
            ("stdbuf --output L rm -rf /", Posix),
            ("echo /dev/sda | xargs --replace wipefs -a {}", Posix),
            ("\"/bin/rm\" -rf /", Posix),
            (r"C:\Windows\System32\rmdir.exe /s /q C:\srv", Windows),
            (r#""C:\Windows\System32\rmdir.exe" /s /q C:\srv"#, Windows),
            (r"C:\Windows\System32\rmdir.exe /s /q C:\srv", Shell::Any),
            (r#""C:\Windows\System32\rmdir.exe" /s /q C:\srv"#, Shell::Any),
        ] {
            assert_eq!(classify(c, shell), Destructive, "{c}");
        }

        // m1: zsh printf flags before `--`.
        for c in ["printf -r -v var fmt", "printf -rv var fmt", "printf -s x", "printf -z x", "printf -u 2 x"] {
            assert_ne!(classify(c, Posix), ReadOnly, "{c}");
        }
        assert_eq!(classify("printf '%s\\n' ok", Posix), ReadOnly);
        assert_eq!(classify("printf -- '-x\\n'", Posix), ReadOnly);
    }
}
