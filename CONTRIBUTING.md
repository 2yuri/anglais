# Contributing

Issues and pull requests are welcome.

## Reporting an app where anglais does not work

Say which app it is and what happened: no icon, no Accept button, or text that was not replaced. Then reproduce it and attach the output of:

```sh
/usr/bin/log show --predicate 'subsystem == "com.yurimiguel.anglais"' --last 5m
```

The log contains app identifiers, field types and lengths. It does not contain your text.

## Changing the code

- Run `swift test` before you open a pull request, and add a test for anything that can live in `AnglaisCore`.
- If you change a prompt, set `OPENAI_API_KEY` so the live tests run too, and try several texts more than once: answers vary between calls.
- Never paste over text without first checking that it is still what was reviewed.
- Every phrase of the interface goes in `Phrase.swift`, in all six languages. A test checks that none is missing.
- Never log the user's text.
