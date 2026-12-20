---
name: browser-cdp
description: Drive Chrome over CDP when Break gives a debugging URL or port, asks you to use his laptop Chrome on claw or grapple, or wants to share a tab. Open, read and interact with your own tab using cdp.
---

# Drive a Chrome tab

Use the reachable HTTP debugging URL Break gives you as `url`. The client also
accepts a browser WebSocket URL ending in `/devtools/browser/<id>`.

For Break’s laptop Chrome, run the matching command in a separate shell:

| Browser | Command |
|---|---|
| Break’s hand-started Chrome on claw, port 9555 | `laptop-chrome claw --port 9555` |
| Managed Chrome on claw | `laptop-chrome claw` |
| Managed Chrome on grapple | `laptop-chrome grapple` |

The managed commands start or reuse the laptop’s dedicated Chrome service.
The laptop needs to be awake with Break signed into the desktop. Use the
verified local HTTP URL the helper prints as `url`. Keep the helper running
while attached. If the tunnel drops, run it again and reconnect to your tab.

## Work in your own tab

```sh
tab=$(cdp "$url" open) && echo "$tab"
cdp "$url" "$tab" nav 'https://example.org/'
cdp "$url" "$tab" eval '({title: document.title, text: document.body.innerText.slice(0, 2000)})'
```

Keep the URL and exact tab ID between shell calls. Navigation can return
before the page finishes rendering. Check for the expected heading or control.
Choose selectors from the page, then act and verify the result. For example,
on a search page with a field named `q` and a submit button:

```sh
cdp "$url" "$tab" click 'input[name=q]'
cdp "$url" "$tab" type 'opening hours'
cdp "$url" "$tab" click 'button[type=submit]'
cdp "$url" "$tab" eval 'document.body.innerText.slice(0, 2000)'
cdp "$url" "$tab" shot "$DCCC_WORKSPACE/results.png"
```

Use pi's read tool to view the PNG. A click uses the rendered element's
center. If it is covered, inspect the page for a dialog or a visible control.

## Log in with the personal-box broker

Bring your tab forward with `cdp "$url" "$tab" front`. Verify the expected
HTTPS origin, click the password field, then check focus without reading its
value. For example:

```sh
cdp "$url" "$tab" click 'input[type=password]'
cdp "$url" "$tab" eval '({origin: location.origin, field: document.activeElement.type})'
dccc secret fill --entry "$entry" --cdp "$url"
```

Use the entry name Break supplied and the **local HTTP endpoint** for
`--cdp`, such as `http://127.0.0.1:19555`. The broker uses personal-pass.
After Break approves a first grant, refocus the field and repeat the command.
For a one-time code, click its input and add `--otp`. The broker needs exactly
one tab with a focused input. If focus is ambiguous, coordinate with Break
or the other tab owner. Keep password and code values out of shell commands,
screenshots and page reads.

## Hand the tab to Break

Run `cdp "$url" "$tab" front`, tell Break the page title and what needs his
input, then pause all observation and input until he hands the tab back.
Resume with the saved ID and check the page title or heading. If the tunnel
dropped, rerun the same helper command and use its printed URL with that ID. If the
tab is gone, open your own new tab.

When Break is finished with a tab you created, run `cdp "$url" "$tab" close`.
Leave tabs he still needs open. Stop only your helper process. Chrome and
other people's tabs stay open.
