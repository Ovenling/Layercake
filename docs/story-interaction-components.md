# Story interactions

Five native, editable builders are available on ordinary `add` and `Layercake.components`. All return `{root, parts, set_state, add}`. Their root is a retained group; `parts.content` clips its children. State can contain `Layercake.state.derived` values. Seeking samples authored state directly and never reads the wall clock.

```lua
local poll = scene.add:story_poll{
  question = 'What should we make next?',
  answers = {
    {id='notes', label='Better notes', votes=32},
    {id='timer', label='A gentler timer', votes=18},
  },
  selected = 'notes', reveal = 1,
}
poll:set_state{selected='', reveal=.5}
```

## Shared contract

`x`, `y`, `opacity`, and `name` are editable placement options. `width`, `height`, `font_size` (default 16, integer 8–128), `font_family`, and `font_weight` are fixed after construction. All dimensions are at most 4096. Colors are editable: `color`, `muted_color`, `accent`, `surface_color`, `secondary_color`, `border_color`, `success_color`, and `error_color`; omitted colors inherit the component theme. Native text is measured, uses integral sizes of at least 8 pixels, and fits or truncates prose within its assigned box. Numeric readouts must fit completely; otherwise creation or the patch fails.

Text must be valid UTF-8 and at most 65536 bytes. Colors use the shared parser and publish canonical `#AARRGGBB` values. All numbers must be finite. Initial options and patches are copied. Invalid initial state is rejected before allocating nodes; invalid patches preserve the previous state. Answers must be a dense array of 2–4 records with unique nonempty string IDs. IDs, order, and count are fixed for each instance; patches that edit answers provide the complete array. There are no content callbacks or external services in these five builders.

## `story_poll`

Default size 520×340; minimum 280×240. Options: `question` (default “What should we make next?”), `answers`, `selected` (answer ID or `''` for none), and `reveal` (0–1, default 1). Each answer has `id`, editable `label`, and editable integer `votes` (0–1,000,000,000,000; default 0). Defaults are `make`/“Make something”/24 and `share`/“Share an idea”/16.

Bars represent `votes / total * reveal`. Zero total produces empty bars and 0.0% for every answer. Percentages are rounded explicitly to one decimal place and fade with `reveal`; exact grouped vote counts and total remain visible. Selected answers retain an accent outline and filled letter badge.

Parts: `background`, `eyebrow`, `question`, `total`, `status`, and `answers[id]` containing `root`, `background` (also `track`), `fill`, `mark`, `letter`, `label`, `votes`, `percent`.

## `quiz_sticker`

Default size 520×360; minimum 280×280. Options: `question`, `answers` (`{id,label}`), `selected` (ID or `''`), `correct` (a required existing ID; defaults to the second answer), `reveal` (0–1, default 1), and `explanation`. Defaults offer three answers about making an idea clear. An unrevealed choice uses the accent. Revealing outlines the correct answer in `success_color`, marks an incorrect selected answer in `error_color`, and reveals the result and explanation. A selected correct answer reads “Correct answer”; an incorrect answer identifies the correct letter. Reveal without a selection identifies the answer.

Parts: `background`, `eyebrow`, `question`, `result` (group), `result_label`, `explanation`, and `answers[id]` with `root`, `background`/`track`, `fill`, `mark`, `letter`, `label`.

## `question_sticker`

Default size 520×340; minimum 280×240. Editable options: `prompt` (default “What would you love to know?”), `response` (default “The best ideas begin with a good question.”), `author` (default “Alex Morgan”), and `reveal` (0–1, default 1). Response and author fade together inside a retained answer panel. Hidden response text is validated too.

Parts: `background`, `eyebrow`, `prompt`, `response_panel`, `response_background`, `response_rule`, `response`, `author`, `hint`.

## `emoji_slider`

Default size 520×300; minimum 280×240. Editable options: `prompt`, `value` (0–1, default .65), and optional `average` (0–1; `false` hides it). The selected value moves a native vector face and changes its smile curvature; the average is an independent marker. Selected and community-average readouts show percentages rounded to at most two decimal places, without trailing zeros: `.237` reads `23.7%`, and `.123456` reads `12.35%`. The face and average marker retain the complete authored values. No emoji font is required. The default prompt is “How much do you love this idea?”.

Parts: `background`, `eyebrow`, `prompt`, `track`, `fill`, `average`, `face` (group), `face_background`, `left_eye`, `right_eye`, `mouth`, `value`, `average_label`.

## `countdown_sticker`

Default size 560×300; minimum 320×220. Editable options: `title` (default “The next chapter starts soon”), `remaining_seconds` (integer 0–999,999,999; default 90,061), `active_label` (default “Save the moment”), and `expired_label` (default “It’s time!”). Seconds split exactly into days and 0–23 hours / 0–59 minutes / 0–59 seconds. Days have a minimum of two digits and can grow. At zero, the status becomes `expired_label`. Negative and fractional values reject.

For a moving countdown, author its remaining seconds explicitly:

```lua
remaining_seconds = Layercake.state.derived(function(ctx)
  return math.max(0, 90 - math.floor(ctx.time))
end)
```

Parts: `background`, `eyebrow`, `title`, `status`, and `units.days`, `.hours`, `.minutes`, `.seconds`, each with `root`, `background`, `value`, `label`.
