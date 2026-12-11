---
name: browser-cdp
description: Drive Chrome over CDP when Break gives a debugging URL or port, asks you to use his browser on claw, or wants to share a tab. Open, read and interact with your own tab using cdp.
---

# Drive a Chrome tab

Use the reachable HTTP debugging URL Break gives you as `url`. The client also
accepts a browser WebSocket URL ending in `/devtools/browser/<id>`.

For Chrome on claw, use the route granted to the box:

- **Forwarding-only key for 9555.** Break starts Chrome on claw with debugging
  port 9555. From the box, run this in a separate shell using the configured
  SSH host and key:

  ```sh
  ssh -S none -NT -o BatchMode=yes -o StrictHostKeyChecking=yes -o ExitOnForwardFailure=yes \
    -L 127.0.0.1:19555:127.0.0.1:9555 breakds@claw
  ```

  Leave SSH running. In your working shell, set `url=http://127.0.0.1:19555`
  and check `curl -fsS --max-time 5 "$url/json/version" | jq -er .Browser`.
  If SSH reports the local port is busy, choose another free local port in
  both places. Keep the claw port at 9555. If Chrome is unreachable, ask
  Break to check his browser. This key permits only the forward.
- **Helper-enabled key.** Run `laptop-chrome claw` for the dedicated Chrome,
  or `laptop-chrome claw --port PORT` for Break's specified debugging port.
  Leave the helper running in a separate shell and use the local HTTP URL it
  prints.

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
dropped, reopen the same tunnel and use its local URL with that ID. If the
tab is gone, open your own new tab.

When Break is finished with a tab you created, run `cdp "$url" "$tab" close`.
Leave tabs he still needs open. Stop only your SSH or helper process. Chrome and
other people's tabs stay open.
