# Social Studio

Twenty-four native components for social-media motion graphics. Each builder
creates editable Layercake nodes and exposes `root`, `parts`, a bound `add`
namespace, and atomic `set_state` updates. They add to the retained social post,
profile, story sequence, comment thread, and reaction burst components.

| Group | Builders | Guide |
|---|---|---|
| Story interactions | `story_poll`, `quiz_sticker`, `question_sticker`, `emoji_slider`, `countdown_sticker` | [Story interactions](story-interaction-components.md) |
| Post formats | `link_preview`, `reshare_card`, `thread_post`, `short_video` | [Post formats](social-format-components.md) |
| Discovery | `story_highlights`, `mention_chip`, `hashtag_board`, `creator_list`, `social_link_hub` | [Discovery and identity](social-discovery-components.md) |
| Creator and livestream | `subscriber_alert`, `donation_alert`, `raid_alert`, `stream_goal`, `pinned_comment` | [Creator graphics](creator-live-components.md) |
| Insights and planning | `post_insights`, `video_retention`, `audience_breakdown`, `engagement_heatmap`, `posting_schedule` | [Insights and planning](social-insight-components.md) |

All 24 live in ordinary `add`:

```lua
local quiz = scene.add:quiz_sticker {
  question = 'Which detail makes motion feel natural?',
  answers = {
    {id='timing', label='Timing'},
    {id='resolution', label='Resolution'},
  },
  correct = 'timing',
}
```

See the individual guides for exact option names and answer-record formats.
Media slots accept arbitrary native Layercake components through callbacks;
they do not require image assets or a browser. Data and timestamps are authored
by the composition, so seeks are repeatable and no external platform is needed.

Collections retain their IDs, order and node topology. Text, numbers, colors,
selection and progress update existing parts. Invalid setup is rejected before
allocation; invalid state patches do not partially alter a component. Fonts and
dimensions are fixed after creation. Exact integer and currency readouts never
silently truncate; descriptive labels fit their native text boxes.

The complete library contains
215 canonical builders, including the [YouTube controls](youtube-controls.md);
chart, diagram and math namespaces are unchanged.
