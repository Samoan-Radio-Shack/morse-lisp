# morse-lisp

Converts text to Morse code and back from the command line, and can play it as tones. It's a Common Lisp port of [morse](https://github.com/Samoan-Radio-Shack/morse), without the GUI, and builds on macOS, Windows and Linux with [SBCL](https://www.sbcl.org).

```
$ ./morse encode "Hello World"
┌─ Input (Text) ────────────────────────────────────────
│  Hello World
├─ Output (Morse) ──────────────────────────────────────
│  .... . .-.. .-.. --- / .-- --- .-. .-.. -..
└────────────────────────────────────────────────────────
```

## Build it

Install SBCL: `brew install sbcl` on macOS, `sudo apt-get install sbcl` on Debian or Ubuntu, or the installer from [sbcl.org](https://www.sbcl.org/platform-table.html) on Windows. It needs nothing from Quicklisp. Then, from this folder:

```bash
sbcl --non-interactive --load build.lisp
```

That saves `morse` (`morse.exe` on Windows), a standalone executable that runs without SBCL installed.

## Run it

```bash
./morse encode "Hello World"
./morse decode ".... . .-.. .-.. --- / .-- --- .-. .-.. -.."
./morse encode --play "SOS"
./morse --help
```

`.` is a dot and `-` a dash, one space separates letters, and ` / ` separates words. It knows A to Z in either case, 0 to 9, and `. , ? ! - / @ ( )`. [SPEC.md](SPEC.md) has every rule, and every error message.

## Sound

`--play` plays a 700 Hz tone at about 20 words a minute, through the system's own player: `afplay` on macOS, PowerShell on Windows, and on Linux the first of `paplay`, `pw-play`, `aplay`, `play` and `ffplay` it finds. With none of those, it prints a warning and skips the sound.

## Tests

```bash
sbcl --non-interactive --load test.lisp
```

They cover the conversion, the WAV it plays and the command line, and CI runs them on macOS, Ubuntu and Windows. None plays sound.

## License

MIT, as [morse](https://github.com/Samoan-Radio-Shack/morse) is. See [LICENSE](LICENSE).
