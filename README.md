# ANSIwrap

## About

ANSIwrap is a Micro editor plugin for working with ANSI escape sequences directly inside the editor.

It is aimed at people who write shell scripts, inspect terminal output, edit logs, or simply want a fast way to insert ANSI color codes without leaving Micro.

![Banner](/banner.gif)

The plugin gives you two modes of operation:

- `033` inserts **literal** escape sequences such as `\033[31m`
- `ESC` inserts the **real** escape character (`ASCII 27`)

That difference matters:

- `033` is what you want in source files, scripts, templates, and text that should remain readable as text.
- `ESC` is what you want when you want the actual control character to be present in the file.

ANSIwrap can wrap selected text, insert an opening escape at the cursor, toggle an existing wrapper, and strip ANSI sequences from text.

## Features

- Wrap selected text with ANSI open/close sequences
- Insert only the opening sequence when nothing is selected
- Toggle wrapping on selected text
- Strip ANSI sequences from text
- Use literal mode (`033`) or real-escape mode (`ESC`)
- Use common style names like `bold`, `underline`, and `strike`
- Use style negation shortcuts like `-1`, `-5`, or `-0`
- Use named colors such as `red`, `green`, `blue`, and more
- Use 256-color values from `0` to `255`
- Use truecolor RGB with `R255 G100 B10`
- Use compact RGB syntax such as `rgb(255,100,10)`
- Use foreground or background color prefixes
- Reject ambiguous or incomplete input with clear errors

## Installation

Install the plugin into Micro’s plugin directory:

```bash
mkdir -p $HOME/.config/micro/plug
cd $HOME/.config/micro/plug
git clone https://github.com/BuriXon-code/micro-ansiwrap-plugin.git ansiwrap
```

> [!NOTE]
> For some reason it is necessary to change the name of the directory where the plugin is saved.
> 
>  Plugin in `micro-ansiwrap-plugin` directory does not work.

After cloning the repository, restart Micro.

The plugin should then be available as `033` and `ESC` in the command bar.

## Usage

ANSIwrap works by parsing the arguments you type after the command name.

The general idea is simple:

- if text is selected, the plugin wraps the selection
- if nothing is selected, the plugin inserts only the opening sequence at the cursor
- if `toggle` is used, the plugin tries to remove the matching wrapper when the selection is already wrapped
- if `strip` is used, the plugin removes ANSI escape sequences

### Main commands

| Command | Meaning |
|---|---|
| `033` | Insert literal ANSI sequences |
| `ESC` | Insert real escape characters |

### Selection behavior

When you have a selection, ANSIwrap wraps the selected text:

```text
033 bold green
ESC bold green
```

Example result in literal mode:

```text
\033[1;32mTEXT\033[0m
```

Example result in real mode:

```text
<ESC>[1;32mTEXT<ESC>[0m
```

When there is no selection, only the opening sequence is inserted at the cursor position. This is useful when you want to keep typing after the escape code.

> [!TIP]
> The `033` command will be useful if you are writing a script and want to display text in echo or printf (or equivalents): `echo -e "\033[1mText\e[0"`.
> The `ESC` command will be useful if you are editing logs, writing a file in plain text and intend to display it using e.g. cat: `cat file.txt`.

### Mixing options

You can freely mix style options, color options, and RGB values in one command.

Examples:

```text
033 R200 G100 B10 -1 -5
033 bold red
033 bg 196 underline
ESC R255 G255 B255 strike
ESC bg 0 dim
```

The command parser combines the options into one ANSI sequence.

That means you can do things like:

- set a color
- add one or more styles
- use foreground and background colors
- use literal or real escape mode

in a single command.

### Literal vs real escape mode

#### `033`

This mode inserts text that looks like ANSI, but is still plain text:

```text
\033[31m
\033[1;32m
\033[0m
```

Use this mode when you are editing:

- shell scripts
- `printf` / `echo` examples
- documentation
- template files
- any source text where the escape sequence should stay visible

#### `ESC`

This mode inserts the real escape byte (`ASCII 27`).

Use this mode when you want the file to contain actual terminal control characters.

### Toggle mode

Use `toggle` to switch wrapping behavior:

```text
033 toggle bold red
ESC toggle bg 196
```

If the selected text is already wrapped with the same sequence, the wrapper is removed.

If it is not wrapped, the wrapper is applied.

### Strip mode

Use `strip` to remove ANSI escape sequences:

```text
033 strip
ESC strip
```

This removes ANSI sequences from the selected text.

### Reset and clear

The plugin treats `clear`, `reset`, `0`, and `-0` as special cases.

| Input | Meaning |
|---|---|
| `033 clear` | Insert literal reset sequence |
| `ESC clear` | Insert real reset sequence |
| `033 0` | Insert 256-color foreground value `0` |
| `033 -0` | Insert reset sequence |
| `033 clear bold` | Insert style-off code for bold (`21m`) |
| `033 -0 bold` | Same as `clear bold` |

### Style options

ANSIwrap supports the following styles:

| Style | ANSI code | Notes |
|---|---:|---|
| `bold` | `1` | Also available as `-1` |
| `dim` | `2` | Also available as `-2` |
| `italic` | `3` | Also available as `-3` |
| `underline` | `4` | Also available as `-4` |
| `blink` | `5` | Also available as `-5` |
| `reverse` | `7` | Also available as `-7` |
| `hidden` | `8` | Also available as `-8` |
| `strike` | `9` | Also available as `-9` |

Style-off behavior is supported through `clear` or `-0` combined with style names:

| Input | Result |
|---|---|
| `033 clear bold` | `21m` |
| `033 -0 bold` | `21m` |
| `033 clear underline` | `24m` |
| `033 -0 strike` | `29m` |

> Same for `ESC` command.

### Color options

#### Named colors

You can use simple color names:

| Name | Foreground | Background |
|---|---:|---:|
| `black` | `30` | `40` |
| `red` | `31` | `41` |
| `green` | `32` | `42` |
| `yellow` | `33` | `43` |
| `blue` | `34` | `44` |
| `magenta` | `35` | `45` |
| `cyan` | `36` | `46` |
| `white` | `37` | `47` |

#### 256-color values

You can pass a number from `0` to `255`:

```text
033 196
ESC bg 240
033 fg 0
```

Rules:

- plain number means 256-color foreground
- `bg 240` means 256-color background
- only one color value is allowed per command

#### Truecolor RGB

You can specify colors with RGB channels:

```text
033 R255 G255 B255
ESC R0 G128 B255
033 bg R20 G40 B60
ESC rgb(255,100,10)
```

Rules:

- all three channels must be present
- each channel must be between `0` and `255`
- the channel prefix letters must be used exactly as `R`, `G`, and `B`
- one command may contain only one final color specification

#### Color prefixes

You can explicitly choose foreground or background behavior.

| Prefix | Meaning |
|---|---|
| `fg` | Foreground color |
| `bg` | Background color |
| `color` | Foreground color |
| `colour` | Foreground color |
| `on` | Background color |
| `background` | Background color |

Examples:

```text
033 fg red
033 bg 196
ESC on blue
ESC background R255 G128 B0
033 fg R200 G100 B10 -1 -5
```

### Valid combinations

Here are examples of valid commands:

```text
033 bold green
033 -1 red
033 196
033 R255 G255 B255
033 R200 G100 B10 -1 -5
033 bg 240 underline
033 clear
033 clear bold
033 toggle underline blue
033 strip

ESC bold green
ESC bg 196
ESC R255 G0 B0
ESC toggle strike magenta
ESC strip
```

### Invalid combinations

ANSIwrap intentionally rejects ambiguous or incomplete input.

Examples that should fail:

```text
033 250 50 100
033 R255 G255
033 foo bar
033 strip bold
033 bg 12 13
033 red green
```

Typical reasons for failure:

- more than one color specification
- incomplete RGB input
- unknown token
- `strip` used with extra arguments
- conflicting color arguments

## License

ANSIwrap is released under the MIT License.

The full license text should be included in the repository as `LICENSE`.

```text
MIT License

Copyright (c) 2026 Kamil BuriXon Burek

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction...
```

## Support
### Contact me:
For any issues, suggestions, or questions, reach out via:

- *Email:* support@burixon.dev
- *Contact form:* [Click here](https://burixon.dev/contact/)
- *Bug reports:* [Click here](https://burixon.dev/bugreport/#micro-ansiwrap-plugin)

### Support me:
If you find this script useful, consider supporting my work by making a donation:

[**Donations**](https://burixon.dev/donate/)

Your contributions help in developing new projects and improving existing tools!
