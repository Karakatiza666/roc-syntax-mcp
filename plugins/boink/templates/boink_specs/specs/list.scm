; A spec of Shopping.boink: type, add, tick, clear. Strings are double-quoted, and `;`
; starts a comment.
(test "Shopping: add two items, tick one, clear the ticked"
  (setup
    (app "app.roc"))
  (steps
    (expect-count (css "li") 0)
    (fill (label "New item") "milk")
    (expect-value (label "New item") "milk")
    (click (role button :name "Add"))
    ; TRAP: (expect-value (label "New item") "") fails here natively with got "milk",
    ; although Add cleared the draft. Native.check still reads the text that `fill` typed
    ; once the app sets the field back to the value it had before. The desktop runner
    ; passes it. Check the result through text instead.
    (fill (label "New item") "eggs")
    ; (press "Enter") with no locator presses the key on the focused element.
    (press "Enter")
    (expect-count (css "li") 2)
    (expect-text (css "li" :nth 1) "eggs")
    ; (expect-calls N) counts the hole and key calls of the last step, and (expect-writes N)
    ; counts its DOM writes. Native.check runs the template's `view`, which carries no
    ; read sets, so it calls every hole: 9 here, although Note writes only `note`. This
    ; app's `main` has no `ops`, so the desktop runner lowers `view` and counts 9 too. Put
    ; `ops` in `main` and the desktop calls 1 hole there, and the spec fails: "fail 10
    ; expect-calls 9 # 27:5: got 1". Expect-calls counts belong to one build of the app.
    (click (role button :name "Note"))
    (expect-calls 9)
    (expect-writes 1)
    ; An item write refreshes only its item and the holes outside the list: 7 calls, not 9.
    (check (role checkbox :name "eggs"))
    (expect-checked (role checkbox :name "eggs") true)
    (expect-calls 7)
    (expect-writes 3)
    (expect-attr (test-id "left") "data-n" "1")
    (expect-text (test-id "left") "1 left")
    (click (text "Clear done"))
    (expect-calls 5)
    (expect-writes 1)
    (expect-count (css "li") 1)
    ; The render law: the live DOM equals the static render of the model.
    (expect-law)
    ; Host steps (size, scheme, screenshot, ...) go only inside `only`. The runners that
    ; are not named drop these steps, so this spec has 22 steps natively and 24
    ; on Blitz.
    (only blitz
      (size 320 200)
      (screenshot "shots/list.png"))))
