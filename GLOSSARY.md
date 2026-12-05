# GoScope Glossary

Terms GoScope uses to talk about OpenCode Go usage.

**Allowance**
The usage budget of an OpenCode Go plan. GoScope shows it as a percent per usage window, never as dollars.

**Usage window**
One of the three periods the meter reports: rolling (5-hour), weekly, or monthly. Each has a percent used and a reset time.

**Reset time**
When a usage window starts over. Weekly resets Monday 00:00 UTC. Monthly resets on a subscription-anchored date, not the calendar month.

**Meter reading**
A timestamped snapshot of all three usage windows (percent and reset time) from the live meter. GoScope stores its own readings, because the meter keeps no history.

**Remaining allowance**
100% minus the used percent for a usage window. Derived on screen from the latest meter reading, never stored as its own value.

**Usage record**
One row of the usage export: a UTC day, a user, a provider, and a model, with requests, input/output/cache tokens, and cost. A record is identified by its day, user, provider, and model. A later fetch replaces the earlier record for the same key.

**List-price value**
The dollar figure in a usage record, calculated from published model prices. It is not allowance. GoScope shows it only in history, labelled as list-price value.

**Free model**
A model served at no cost (provider `opencode`, for example `deepseek-v4.1-flash-free`). Its requests and tokens appear in history, marked "free", and it adds $0 to dollar totals.

**History**
The usage records and meter readings GoScope keeps for 30 days.

**Local day**
A day in your local time zone, midnight to midnight. GoScope groups history by local day and notes that the source data is in UTC. OpenCode's export groups by UTC day, so a local day can split one UTC day's usage across two days.

**Model usage**
Requests, tokens, and list-price value for one model. Never an allowance share, because the conversion from dollars to allowance is unknown.

**Forecast**
A projection of how much of the monthly allowance will be used by the end of the current monthly window, using only GoScope's own meter readings.

**Pace**
How quickly the monthly allowance is being consumed, as percent per day.

**Projected usage**
The percent of the monthly allowance the current monthly window is expected to reach at its reset time.

**Forecast range**
The slower and faster projected usage consistent with the spread of observed pace.

**Forecast confidence**
How much weight a forecast deserves — Low, Medium, or High — based on how much of the monthly window GoScope has observed and how steady the pace has been.

**Authoritative source**
The meter for allowance (percent and reset times). The usage export is best-effort history only.

**API key**
The OpenCode Go key GoScope uses to read the meter and usage export. It stays on this Mac and is sent only to OpenCode Go.

**Rejected key**
An API key OpenCode Go refuses (it answers 401). GoScope keeps the key and history and asks for a new key. Nothing is deleted automatically.

**Sign-out**
Removes the API key and all history. App preferences stay.

**Delete all local data**
A Settings action that removes the API key and all history, the same as sign-out. There is no export in the first release.
