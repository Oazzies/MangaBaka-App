# Feature suggestions

Ideas to pick up after the API coverage work. Not committed to; each needs its own design pass.

## Year in review

A yearly recap built from the local library stats and `GET /v2/my/activity`: series started and
finished, chapters and volumes read, top genres, highest rated, busiest month. Shareable as an
image.

## Reading reminders for upcoming releases

Local notifications when a volume of a series in the library comes out, using
`GET /v1/works/upcoming` (already loaded on Home). Needs a notification permission flow and a
per-series opt out.

## Home screen widget

A "currently reading" widget (Android first) with a +1 chapter action that goes through the
same library update path as the app.
