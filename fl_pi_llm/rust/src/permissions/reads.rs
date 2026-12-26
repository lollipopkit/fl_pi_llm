//! Whether a command whose name says it reads does no more than that as it is
//! written: many readers have an option that writes a file, runs a program or
//! changes what they look at. Read from its words as the shell makes them, in the
//! case they were written.
//!
//! What is not understood is no read: the answer then is to ask.

use cmd_rules::Shell;

/// One word, its quotes taken off.
struct Word {
    text: String,
    /// It holds an expansion, so what it says is not known.
    open: bool,
}

/// [segment], one command, as its words, plus whether an unquoted `{` or `}`
/// appeared; `None` for a quote left open.
fn words(segment: &str, shell: Shell) -> Option<(Vec<Word>, bool)> {
    let mut out = Vec::new();
    let mut word: Option<Word> = None;
    let mut has_unquoted_brace = false;
    let mut chars = segment.chars().peekable();
    let posix = shell == Shell::Posix;
    while let Some(c) = chars.next() {
        if c.is_whitespace() {
            out.extend(word.take());
            continue;
        }
        let word = word.get_or_insert_with(|| Word { text: String::new(), open: false });
        match c {
            '$' if posix && chars.peek() == Some(&'\'') => {
                // ANSI-C quoting (`$'...'`): may produce arbitrary bytes/flags.
                chars.next();
                word.open = true;
                loop {
                    match chars.next()? {
                        '\'' => break,
                        '\\' => {
                            let n = chars.next()?;
                            word.text.push('\\');
                            word.text.push(n);
                        }
                        c => word.text.push(c),
                    }
                }
            }
            '\'' => loop {
                match chars.next()? {
                    '\'' => break,
                    c => word.text.push(c),
                }
            },
            '"' => loop {
                match chars.next()? {
                    '"' => break,
                    // On Windows, `\` is a literal path separator, not an escape,
                    // so `"\$x"` still expands `$x` in PowerShell.
                    '\\' if posix => word.text.push(chars.next()?),
                    c => {
                        word.open |= matches!(c, '$' | '`');
                        word.text.push(c);
                    }
                }
            },
            // Only POSIX treats `\` as an escape outside quotes; on Windows
            // `\$x` still expands `$x` in PowerShell.
            '\\' if posix => word.text.push(chars.next().unwrap_or('\\')),
            c => {
                if matches!(c, '{' | '}') {
                    has_unquoted_brace = true;
                }
                word.open |= matches!(c, '$' | '`');
                word.text.push(c);
            }
        }
    }
    out.extend(word);
    Some((out, has_unquoted_brace))
}

/// The words after a program's name.
struct Args(Vec<Word>);

impl Args {
    fn iter(&self) -> impl Iterator<Item = &str> {
        self.0.iter().map(|w| w.text.as_str())
    }

    fn any_open(&self) -> bool {
        self.0.iter().any(|w| w.open)
    }

    /// Whether one of [letters] is among the options of one letter, which may be
    /// written together (`-uo`).
    fn short(&self, letters: &str) -> bool {
        self.iter().any(|a| a.starts_with('-') && !a.starts_with("--") && a.contains(|c| letters.contains(c)))
    }

    /// Whether an option starts with one of [names]: GNU's take any part of
    /// their name that is no other's.
    fn long(&self, names: &[&str]) -> bool {
        self.iter().any(|a| names.iter().any(|n| a.starts_with(n)))
    }

    fn has(&self, exact: &[&str]) -> bool {
        self.iter().any(|a| exact.contains(&a))
    }
}

/// Explicit allowlist of read-only PowerShell cmdlets that legitimately take
/// a `{ ... }` script block (validated by `script_block_reads`). Never matches
/// Unix programs that happen to contain `-` (such as `apt-cache`).
fn is_ps_script_cmd(program: &str) -> bool {
    matches!(
        program,
        "where-object"
            | "select-object"
            | "sort-object"
            | "measure-object"
            | "compare-object"
            | "group-object"
            | "format-list"
            | "format-table"
            | "format-wide"
            | "format-custom"
    )
}

/// Whether [segment], a command known by its name to read, only reads under [shell].
pub(super) fn only_reads(segment: &str, shell: Shell) -> bool {
    let Some((mut words, has_unquoted_brace)) = words(segment, shell) else { return false };
    if words.is_empty() || words[0].open {
        return false;
    }
    let program = words.remove(0).text.to_lowercase();
    let args = Args(words);
    // Unquoted `{` / `}` is only permitted on Windows for the explicit
    // PowerShell cmdlet allowlist validated token by token by
    // `script_block_reads`; quoted braces (e.g. `awk '{print $1}'`,
    // `docker ps --format '{{.Names}}'`) are unaffected.
    if has_unquoted_brace {
        return shell == Shell::Windows && is_ps_script_cmd(&program) && script_block_reads(segment);
    }
    if args.any_open() {
        return false;
    }
    match program.as_str() {
        "sed" => sed(&args),
        "awk" => awk(&args),
        "git" => git(&args),
        "date" => date(&args),
        "hostname" => hostname(&args),
        "sort" => !args.short("o") && !args.long(&["--o", "--co"]),
        // Its second operand is written to, and a pattern may be two names.
        "uniq" => operands(&args, &["-f", "-s", "-w"]) <= 1 && !args.iter().any(|a| a.contains(['*', '?', '['])),
        // `-v` sets a variable (bash/zsh), and zsh also accepts `-r -v`, `-s`,
        // `-z`, `-u`; reject any short option containing those letters before `--`.
        "printf" => !args
            .iter()
            .take_while(|a| *a != "--")
            .any(|a| a.starts_with('-') && !a.starts_with("--") && a[1..].contains(|c| "vszu".contains(c))),
        "find" => !args.has(&["-exec", "-execdir", "-ok", "-okdir", "-delete", "-fprint", "-fprint0", "-fprintf", "-fls"]),
        "dmesg" => !args.short("cCDEn") && !args.long(&["--cl", "--cons", "--rea"]),
        "ss" => !args.short("KD") && !args.long(&["--k", "--di"]),
        "rg" => !args.has(&["--pre", "--hostname-bin"]) && !args.long(&["--pre=", "--hostname-bin="]),
        "less" | "more" => !args.short("oOk") && !args.long(&["+", "--log", "--LOG", "--lesskey"]),
        "file" => !args.short("C") && !args.long(&["--co"]),
        "route" => route(&args),
        "ifconfig" => ifconfig(&args),
        "docker" | "podman" => !args.has(&["compose"]) || !args.short("o") && !args.long(&["--output"]),
        "kubectl" => !args.long(&["--output-d"]),
        "journalctl" => !args.long(&["--rot", "--va", "--fl", "--syn", "--rel", "--sm", "--se", "--up", "--cursor-"]),
        "apt" | "apt-get" | "apt-cache" => !args.short("oc") && !args.long(&["--opt", "--conf"]),
        "rpm" => {
            !args.short("ED")
                && !args.long(&[
                    "--pipe",
                    "--eval",
                    "--def",
                    "--pred",
                    "--load",
                    "--rcfile",
                    "--macros",
                    "--set",
                    "--rest",
                    "--initdb",
                    "--rebuilddb",
                ])
        }
        _ => true,
    }
}

/// How many words are no option, those in [valued] taking the next.
fn operands(args: &Args, valued: &[&str]) -> usize {
    let mut n = 0;
    let mut after_end = false;
    let mut args = args.iter();
    while let Some(a) = args.next() {
        if after_end {
            n += 1;
        } else if a == "--" {
            after_end = true;
        } else if valued.contains(&a) {
            args.next();
        } else if a == "-" || !a.starts_with('-') {
            n += 1;
        }
    }
    n
}

/// Only read-only query flags and zero operands (an operand sets the hostname).
fn hostname(args: &Args) -> bool {
    const LONG: &[&str] = &[
        "--fqdn",
        "--long",
        "--short",
        "--ip-address",
        "--all-ip-addresses",
        "--domain",
        "--alias",
        "--all-fqdns",
        "--nis",
        "--yp",
        "--version",
    ];
    args.iter().all(|a| {
        if a.starts_with("--") {
            LONG.contains(&a)
        } else if let Some(letters) = a.strip_prefix('-').filter(|l| !l.is_empty()) {
            letters.chars().all(|c| "fsiIdaAy".contains(c))
        } else {
            false
        }
    })
}

/// Only display flags (`-a`, `-s`, `-v`) before an optional single interface name.
fn ifconfig(args: &Args) -> bool {
    let mut ifaces = 0;
    for a in args.iter() {
        if let Some(letters) = a.strip_prefix('-').filter(|l| !l.is_empty()) {
            if ifaces > 0 || !letters.chars().all(|c| "asv".contains(c)) {
                return false;
            }
        } else {
            ifaces += 1;
            if ifaces > 1 {
                return false;
            }
        }
    }
    true
}

/// Only table listing (flags alone) or the `get` subcommand at the subcommand position.
fn route(args: &Args) -> bool {
    let mut iter = args.iter();
    while let Some(a) = iter.next() {
        match a {
            "-A" => {
                if iter.next().is_none() {
                    return false;
                }
            }
            "--" => return false,
            _ if a.starts_with('-') => {}
            sub => return sub == "get",
        }
    }
    true
}

/// Its program may not come from a file, load extensions, pipe to a shell, or
/// accept options permuted after the program (GNU awk permutes options).
fn awk(args: &Args) -> bool {
    let mut program: Option<&str> = None;
    let mut after_end = false;
    let mut iter = args.iter();
    while let Some(a) = iter.next() {
        if after_end {
            program.get_or_insert(a);
            continue;
        }
        if a == "--" {
            after_end = true;
            continue;
        }
        if program.is_none() {
            match a {
                "-F" | "-v" => {
                    if iter.next().is_none() {
                        return false;
                    }
                }
                _ if a.starts_with("-F") || a.starts_with("-v") => {}
                _ if a.starts_with('-') => return false,
                p => program = Some(p),
            }
        } else if a.starts_with('-') && a != "-" {
            return false;
        }
    }
    program.is_some_and(|p| !p.contains('@') && !p.contains('|') && !p.contains('>') && !p.contains("system"))
}

/// Any operand but a format sets the clock, unless told not to (`-j`, BSD).
fn date(args: &Args) -> bool {
    if args.has(&["-j"]) {
        return !args.short("s") && !args.long(&["--se"]);
    }
    let mut args = args.iter();
    while let Some(a) = args.next() {
        match a {
            "-d" | "--date" | "-r" | "--reference" | "-f" | "--file" => {
                if args.next().is_none() {
                    return false;
                }
            }
            "-u" | "--utc" | "--universal" | "-R" => {}
            _ if ["+", "-I", "-d", "-r", "--iso", "--rfc", "--date=", "--reference=", "--file="].iter().any(|p| a.starts_with(p)) => {}
            _ => return false,
        }
    }
    true
}

fn git(args: &Args) -> bool {
    if args.iter().any(|a| a.starts_with("--ext") || a.starts_with("--outp") && !a.starts_with("--output-indicator")) {
        return false;
    }
    let mut rest = args.iter();
    match rest.next() {
        Some("branch") => {
            const LISTS: &[&str] = &["--list", "--merged", "--no-merged", "--contains", "--no-contains", "--points-at"];
            const SHOWS: &[&str] = &["--all", "--remotes", "--verbose", "--show-current", "--ignore-case"];
            const SHAPES: &[&str] = &["--color", "--no-color", "--column", "--no-column", "--sort=", "--format=", "--abbrev", "--no-abbrev"];
            let name = |a: &str| a.split('=').next().unwrap_or_default().to_string();
            // Listing, an operand is what to list; otherwise a branch to make.
            let listing = args.iter().any(|a| LISTS.contains(&name(a).as_str()));
            rest.all(|a| {
                if a.starts_with("--") {
                    LISTS.contains(&name(a).as_str()) || SHOWS.contains(&a) || SHAPES.iter().any(|s| a.starts_with(s))
                } else if let Some(letters) = a.strip_prefix('-') {
                    letters.chars().all(|c| "arvi".contains(c))
                } else {
                    listing
                }
            })
        }
        Some("remote") => match rest.find(|a| !matches!(*a, "-v" | "--verbose")) {
            None | Some("show" | "get-url") => true,
            Some(_) => false,
        },
        _ => true,
    }
}

/// Every script given is one that prints or edits what passes through.
fn sed(args: &Args) -> bool {
    const LONG: &[&str] = &["--quiet", "--silent", "--regexp-extended", "--separate", "--unbuffered", "--null-data", "--posix", "--debug"];
    let mut scripts = 0;
    let mut first = None;
    let mut words = args.0.iter();
    while let Some(w) = words.next() {
        let a = w.text.as_str();
        let script = if let Some(script) = a.strip_prefix("--expression=") {
            Some((script, w.open))
        } else if a.starts_with("--") {
            if !LONG.contains(&a) {
                return false;
            }
            None
        } else if let Some(letters) = a.strip_prefix('-').filter(|l| !l.is_empty()) {
            let (flags, takes) = match letters.strip_suffix('e') {
                Some(flags) => (flags, true),
                None => (letters, false),
            };
            if !flags.chars().all(|c| "nErsuz".contains(c)) {
                return false;
            }
            if takes {
                let Some(next) = words.next() else { return false };
                Some((next.text.as_str(), next.open))
            } else {
                None
            }
        } else {
            first.get_or_insert((a, w.open));
            None
        };
        if let Some((script, open)) = script {
            if open || !sed_script(script) {
                return false;
            }
            scripts += 1;
        }
    }
    scripts > 0 || first.is_some_and(|(script, open)| !open && sed_script(script))
}

/// Whether [script] has none of sed's commands that run (`e`), write (`w`) or are
/// not known here.
fn sed_script(script: &str) -> bool {
    let mut c = script.chars().peekable();
    let blank = |c: &mut std::iter::Peekable<std::str::Chars>| while c.next_if(|x| x.is_whitespace()).is_some() {};
    let digits = |c: &mut std::iter::Peekable<std::str::Chars>| while c.next_if(char::is_ascii_digit).is_some() {};

    // Up to [end] in a literal section (replacement of `s`, halves of `y`),
    // a backslash before it making it plain text.
    fn until_literal(c: &mut std::iter::Peekable<std::str::Chars>, end: char) -> bool {
        while let Some(x) = c.next() {
            if x == end {
                return true;
            }
            if x == '\\' && c.next().is_none() {
                return false;
            }
        }
        false
    }

    // Consume a POSIX bracket expression after the opening `[` has been read:
    // handles `[]...]`, `[^]...]`, `[:class:]`, `[.col.]`, `[=eq=]`, where the
    // delimiter inside `[...]` is literal and does not terminate the pattern.
    fn skip_bracket(c: &mut std::iter::Peekable<std::str::Chars>, end: char) -> bool {
        if c.peek() == Some(&'^') {
            c.next();
        }
        // A leading `]` (immediately after `[` or `[^`) is literal.
        if c.peek() == Some(&']') {
            c.next();
        }
        while let Some(x) = c.next() {
            match x {
                ']' => return true,
                '[' if matches!(c.peek(), Some(':' | '.' | '=')) => {
                    let kind = c.next().unwrap();
                    loop {
                        let Some(ch) = c.next() else { return false };
                        if ch == kind && c.peek() == Some(&']') {
                            c.next();
                            break;
                        }
                    }
                }
                // Reject ambiguous backslash escapes (`\]`, `\\`, `\<end>`) inside
                // bracket expressions where POSIX and GNU sed may diverge.
                '\\' if c.peek().is_some_and(|&ch| ch == ']' || ch == '\\' || ch == end) => return false,
                _ => {}
            }
        }
        false
    }

    // Up to [end] in a regex section (address or `s` pattern), respecting both
    // backslash escapes and POSIX `[...]` bracket expressions.
    fn until_regex(c: &mut std::iter::Peekable<std::str::Chars>, end: char) -> bool {
        while let Some(x) = c.next() {
            if x == end {
                return true;
            }
            if (x == '\\' && c.next().is_none()) || (x == '[' && !skip_bracket(c, end)) {
                return false;
            }
        }
        false
    }

    loop {
        while c.next_if(|x| x.is_whitespace() || matches!(x, ';' | '}')).is_some() {}
        // Which lines.
        loop {
            match c.peek() {
                Some('0'..='9' | '+' | '~') => {
                    c.next();
                    digits(&mut c);
                }
                Some('$') => _ = c.next(),
                Some('/' | '\\') => {
                    let mut end = c.next();
                    if end == Some('\\') {
                        end = c.next();
                    }
                    if !end.is_some_and(|end| !matches!(end, '\\' | '\n') && until_regex(&mut c, end)) {
                        return false;
                    }
                    while c.next_if(|x| matches!(x, 'I' | 'M')).is_some() {}
                }
                _ => {}
            }
            blank(&mut c);
            if c.next_if(|x| matches!(x, ',' | '~')).is_none() {
                break;
            }
            blank(&mut c);
        }
        while c.next_if(|x| *x == '!' || x.is_whitespace()).is_some() {}
        match c.next() {
            None => return true,
            Some('{') => continue,
            Some('p' | 'P' | 'd' | 'D' | '=' | 'n' | 'N' | 'g' | 'G' | 'h' | 'H' | 'x' | 'z' | 'F') => {}
            Some('l' | 'q' | 'Q') => {
                blank(&mut c);
                digits(&mut c);
            }
            Some('s') => {
                let Some(end) = c.next().filter(|&e| !matches!(e, '\\' | '\n')) else { return false };
                if !until_regex(&mut c, end) || !until_literal(&mut c, end) {
                    return false;
                }
                while c.next_if(|x| matches!(x, 'g' | 'p' | 'i' | 'I' | 'm' | 'M' | '0'..='9')).is_some() {}
            }
            Some('y') => {
                let Some(end) = c.next().filter(|&e| !matches!(e, '\\' | '\n')) else { return false };
                if !until_literal(&mut c, end) || !until_literal(&mut c, end) {
                    return false;
                }
            }
            Some(_) => return false,
        }
        if c.peek().is_some_and(|x| !(x.is_whitespace() || matches!(x, ';' | '}'))) {
            return false;
        }
    }
}

/// PowerShell's cmdlets that filter and shape run the code in their braces.
/// Only pure filter expressions over `$_` / `$PSItem` (property reads without
/// method invocations, literals, and comparison/boolean operators) are allowed.
fn script_block_reads(segment: &str) -> bool {
    if segment.contains("::") || segment.contains('`') || segment.contains("$(") || segment.contains('&') {
        return false;
    }
    let mut chars = segment.chars().peekable();
    let mut saw_block = false;
    while let Some(c) = chars.next() {
        match c {
            '\'' => loop {
                match chars.next() {
                    Some('\'') if chars.peek() == Some(&'\'') => _ = chars.next(),
                    Some('\'') => break,
                    Some(_) => {}
                    None => return false,
                }
            },
            '"' => loop {
                match chars.next() {
                    Some('"') => break,
                    Some('$' | '`') | None => return false,
                    Some(_) => {}
                }
            },
            // Outside `{ ... }`, reject any variable/expansion or unmatched `}`.
            '$' | '}' => return false,
            '{' => {
                saw_block = true;
                let mut block = String::new();
                let mut quote: Option<char> = None;
                let mut closed = false;
                while let Some(bc) = chars.next() {
                    if let Some(q) = quote {
                        block.push(bc);
                        if bc == q {
                            if q == '\'' && chars.peek() == Some(&'\'') {
                                block.push(chars.next().unwrap());
                            } else {
                                quote = None;
                            }
                        }
                        continue;
                    }
                    match bc {
                        '\'' | '"' => {
                            quote = Some(bc);
                            block.push(bc);
                        }
                        '{' => return false,
                        '}' => {
                            closed = true;
                            break;
                        }
                        _ => block.push(bc),
                    }
                }
                if !closed || quote.is_some() || !ps_expr_reads(&block) {
                    return false;
                }
            }
            _ => {}
        }
    }
    saw_block
}

/// Validates a PowerShell `{ ... }` script block strictly as a side-effect-free
/// filter expression: `$_`/`$PSItem` property access (never method calls),
/// `$true`/`$false`/`$null`, string/numeric literals, grouping parens, and
/// comparison/boolean operators. Bare identifiers (cmdlets, aliases like `iex`
/// or `ri`, external programs) are rejected.
fn ps_expr_reads(expr: &str) -> bool {
    const OPS: &[&str] = &[
        "-eq", "-ne", "-gt", "-ge", "-lt", "-le",
        "-ceq", "-cne", "-cgt", "-cge", "-clt", "-cle",
        "-ieq", "-ine", "-igt", "-ige", "-ilt", "-ile",
        "-like", "-notlike", "-clike", "-cnotlike", "-ilike", "-inotlike",
        "-match", "-notmatch", "-cmatch", "-cnotmatch", "-imatch", "-inotmatch",
        "-contains", "-notcontains", "-ccontains", "-cnotcontains", "-icontains", "-inotcontains",
        "-in", "-notin", "-cin", "-cnotin", "-iin", "-inotin",
        "-is", "-isnot",
        "-and", "-or", "-xor", "-not",
        "-band", "-bor", "-bxor", "-bnot",
    ];
    let mut chars = expr.chars().peekable();
    let mut tokens = 0usize;
    let mut paren_depth = 0usize;
    while let Some(&c) = chars.peek() {
        if c.is_whitespace() {
            chars.next();
            continue;
        }
        tokens += 1;
        match c {
            '\'' => {
                chars.next();
                loop {
                    match chars.next() {
                        Some('\'') if chars.peek() == Some(&'\'') => _ = chars.next(),
                        Some('\'') => break,
                        Some(_) => {}
                        None => return false,
                    }
                }
            }
            '"' => {
                chars.next();
                loop {
                    match chars.next() {
                        Some('"') => break,
                        Some('$' | '`') | None => return false,
                        Some(_) => {}
                    }
                }
            }
            '$' => {
                chars.next();
                let mut name = String::new();
                while let Some(&ch) = chars.peek() {
                    if ch.is_ascii_alphanumeric() || ch == '_' {
                        name.push(ch);
                        chars.next();
                    } else {
                        break;
                    }
                }
                let lower = name.to_ascii_lowercase();
                if !matches!(lower.as_str(), "_" | "psitem" | "true" | "false" | "null") {
                    return false;
                }
                // Optional chained `.Property` accesses; reject method calls (`.Kill()`).
                while chars.peek() == Some(&'.') {
                    chars.next();
                    let mut prop = String::new();
                    while let Some(&ch) = chars.peek() {
                        if ch.is_ascii_alphanumeric() || ch == '_' {
                            prop.push(ch);
                            chars.next();
                        } else {
                            break;
                        }
                    }
                    if prop.is_empty() {
                        return false;
                    }
                    let mut look = chars.clone();
                    while look.peek().is_some_and(|ch| ch.is_whitespace()) {
                        look.next();
                    }
                    if look.peek() == Some(&'(') {
                        return false;
                    }
                }
            }
            '-' => {
                chars.next();
                if chars.peek().is_some_and(char::is_ascii_alphabetic) {
                    let mut op = String::from('-');
                    while let Some(&ch) = chars.peek() {
                        if ch.is_ascii_alphabetic() {
                            op.push(ch.to_ascii_lowercase());
                            chars.next();
                        } else {
                            break;
                        }
                    }
                    if !OPS.contains(&op.as_str()) {
                        return false;
                    }
                }
            }
            '0'..='9' => {
                while chars.peek().is_some_and(char::is_ascii_digit) {
                    chars.next();
                }
                if chars.peek() == Some(&'.') {
                    chars.next();
                    if !chars.peek().is_some_and(char::is_ascii_digit) {
                        return false;
                    }
                    while chars.peek().is_some_and(char::is_ascii_digit) {
                        chars.next();
                    }
                }
                // Optional PowerShell size suffix (`KB`, `MB`, `GB`, `TB`, `PB`).
                let mut suffix = String::new();
                while chars.peek().is_some_and(char::is_ascii_alphabetic) {
                    suffix.push(chars.next().unwrap().to_ascii_lowercase());
                }
                if !suffix.is_empty() && !matches!(suffix.as_str(), "kb" | "mb" | "gb" | "tb" | "pb") {
                    return false;
                }
            }
            '(' => {
                chars.next();
                paren_depth += 1;
            }
            ')' => {
                chars.next();
                if paren_depth == 0 {
                    return false;
                }
                paren_depth -= 1;
            }
            '!' | '+' | '*' | '/' | '%' | ',' => {
                chars.next();
            }
            _ => return false,
        }
    }
    tokens > 0 && paren_depth == 0
}
