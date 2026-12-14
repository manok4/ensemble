# Browser impact

Trace only affected behaviour. Start with the request, planned checks and review edits. Follow each changed value or decision through writes, jobs, caches, responses and client bindings to its first visible outcome on each path. Check calculated values even with an unchanged schema, ordering, nulls, validation errors, and role changes that hide or enable actions. A backend filename proves nothing.

- **Required** (`needs_browser: true`). Keep every planned check and add discoveries. Give each distinct result a stable B number, screen, data or role, action and independently expected result. Example: `B1: With two $5 items, refresh Cart and see $10`. Never derive the expectation from the response under test.
- **Isolated** (`false`). Name the terminal consumer and why no page or action changes, such as diagnostic logging with no application reader. Require this evidence for every changed path before skipping.
- **Uncertain** (`true`). Name any unresolved consumer or missing diff. Investigate it. Run attributable checks but block automatic completion while any impact lacks a concrete check. Neither zero flows nor an unrelated passing flow resolves it.

`--browser` forces browser testing. `--system-only` is diagnostic and cannot clear a browser requirement.
