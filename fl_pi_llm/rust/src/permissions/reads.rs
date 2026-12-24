//! Whether a command whose name says it reads does no more than that as it is
//! written: many readers have an option that writes a file, runs a program or
//! changes what they look at. Read from its words as the shell makes them, in the
//! case they were written.
//!
//! What is not understood is no read: the answer then is to ask.

/// One word, its quotes taken off.
struct Word {
    text: String,
    /// It holds an expansion, so what it says is not known.
    open: bool,
}

/// [segment], one command, as its words; `None` for a quote left open.
fn words(segment: &str) -> Option<Vec<Word>> {
    let mut out = Vec::new();
    let mut word: Option<Word> = None;
    let mut chars = segment.chars();
    while let Some(c) = chars.next() {
        if c.is_whitespace() {
            out.extend(word.take());
            continue;
        }
        let word = word.get_or_insert_with(|| Word { text: String::new(), open: false });
        match c {
            '\'' => loop {
                match chars.next()? {
                    '\'' => break,
                    c => word.text.push(c),
                }
            },
            '"' => loop {
                match chars.next()? {
                    '"' => break,
                    '\\' => word.text.push(chars.next()?),
                    c => {
                        word.open |= matches!(c, '$' | '`');
                        word.text.push(c);
                    }
                }
            },
            // The last of the line is a path's (`dir C:\\`), or joins the next
            // line, which is judged by itself.
            '\\' => word.text.push(chars.next().unwrap_or('\\')),
            c => {
                word.open |= matches!(c, '$' | '`');
                word.text.push(c);
            }
        }
    }
    out.extend(word);
    Some(out)
}

/// The words after a program's name.
struct Args(Vec<Word>);

impl Args {
    fn iter(&self) -> impl Iterator<Item = &str> {
        self.0.iter().map(|w| w.text.as_str())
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

/// Whether [segment], a command known by its name to read, only reads.
pub(super) fn only_reads(segment: &str) -> bool {
    let Some(mut words) = words(segment) else { return false };
    if words.is_empty() {
        return false;
    }
    let program = words.remove(0).text.to_lowercase();
    let args = Args(words);
    match program.as_str() {
        "sed" => sed(&args),
        "awk" => awk(&args),
        "git" => git(&args),
        "date" => date(&args),
        "sort" => !args.short("o") && !args.long(&["--o", "--com"]),
        "uniq" => operands(&args, &["-f", "-s", "-w"]) <= 1,
        "find" => !args.has(&["-exec", "-execdir", "-ok", "-okdir", "-delete", "-fprint", "-fprint0", "-fprintf", "-fls"]),
        "dmesg" => !args.short("cCDEn") && !args.long(&["--cl", "--cons", "--rea"]),
        "ss" => !args.short("KD") && !args.long(&["--k", "--di"]),
        "rg" => !args.has(&["--pre", "--hostname-bin"]) && !args.long(&["--pre=", "--hostname-bin="]),
        "less" | "more" => !args.short("oOk") && !args.long(&["+", "--log", "--LOG", "--lesskey"]),
        "file" => !args.short("C") && !args.long(&["--comp"]),
        "route" => args.iter().all(|a| a.starts_with('-')) || args.has(&["get"]),
        "ifconfig" => operands(&args, &[]) <= 1,
        "docker" | "podman" => !args.has(&["compose"]) || !args.short("o") && !args.long(&["--output"]),
        "kubectl" => !args.long(&["--output-d"]),
        "journalctl" => !args.long(&["--rot", "--va", "--fl", "--syn", "--rel", "--sm", "--se", "--up", "--cursor-f"]),
        "apt" | "apt-cache" => !args.short("oc") && !args.long(&["--opt", "--conf"]),
        "rpm" => !args.short("ED") && !args.long(&["--pipe", "--eval", "--def", "--load", "--rcfile", "--macros"]),
        _ => !segment.contains('{') || script_block_reads(&program, segment),
    }
}

/// How many words are no option, those in [valued] taking the next.
fn operands(args: &Args, valued: &[&str]) -> usize {
    let mut n = 0;
    let mut args = args.iter();
    while let Some(a) = args.next() {
        if valued.contains(&a) {
            args.next();
        } else if a == "-" || !a.starts_with('-') {
            n += 1;
        }
    }
    n
}

/// Its program may not come from a file, nor may anything be loaded; what it
/// writes or runs is seen in the whole line.
fn awk(args: &Args) -> bool {
    let mut args = args.iter();
    while let Some(a) = args.next() {
        match a {
            "-F" | "-v" => _ = args.next(),
            _ if a.starts_with("-F") || a.starts_with("-v") => {}
            _ if a.starts_with('-') => return false,
            program => return !program.contains('@'),
        }
    }
    false
}

/// Any operand but a format sets the clock, unless told not to (`-j`, BSD).
fn date(args: &Args) -> bool {
    if args.has(&["-j"]) {
        return true;
    }
    let mut args = args.iter();
    while let Some(a) = args.next() {
        match a {
            "-d" | "--date" | "-r" | "--reference" | "-f" | "--file" => _ = args.next(),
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
    // Up to [end], a backslash before it making it plain text.
    fn until(c: &mut std::iter::Peekable<std::str::Chars>, end: char) -> bool {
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
                    if !end.is_some_and(|end| until(&mut c, end)) {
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
            Some(how @ ('s' | 'y')) => {
                let Some(end) = c.next() else { return false };
                if !until(&mut c, end) || !until(&mut c, end) {
                    return false;
                }
                while how == 's' && c.next_if(|x| matches!(x, 'g' | 'p' | 'i' | 'I' | 'm' | 'M' | '0'..='9')).is_some() {}
            }
            Some(_) => return false,
        }
        if c.peek().is_some_and(|x| !(x.is_whitespace() || matches!(x, ';' | '}'))) {
            return false;
        }
    }
}

/// PowerShell's cmdlets that filter and shape run the code in their braces, which
/// reads as long as it compares and names only other reads.
fn script_block_reads(program: &str, segment: &str) -> bool {
    const READS: &[&str] = &["get", "test", "select", "where", "measure", "compare", "format", "convertto", "group", "sort", "out"];
    if !program.contains('-') {
        return true;
    }
    let lower = segment.to_lowercase();
    let is_name = |c: char| c.is_ascii_alphanumeric() || c == '-' || c == '_';
    !lower.contains("::")
        && lower.split(|c| !is_name(c)).filter(|w| w.chars().next().is_some_and(|c| c.is_ascii_alphabetic())).all(|w| match w.split_once('-') {
            Some((verb, _)) => READS.contains(&verb),
            None => true,
        })
}
