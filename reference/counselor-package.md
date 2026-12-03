# counselor: Voice-Powered Code Review for Human Oversight of AI-Assisted Development

Intercepts 'git' commits and engages the developer in a voice
conversation to review code changes, such as those written by an AI
coding assistant, before they are committed. The conversation is driven
from R with 'ellmer' and 'Claude'. Voice input and output run through
'Pipecat' <https://www.pipecat.ai/> pipelines using 'Deepgram'
speech-to-text and 'Cartesia' or 'Deepgram' text-to-speech. Credentials
are masked before a diff is sent for review, and nothing is committed
without the developer's explicit approval.

## See also

Useful links:

- <https://github.com/dalyanalytics/counselor>

- <https://dalyanalytics.github.io/counselor/>

- Report bugs at <https://github.com/dalyanalytics/counselor/issues>

## Author

**Maintainer**: Jasmine Daly <jasmine@dalyanalytics.com> \[copyright
holder\]

Authors:

- Jasmine Daly <jasmine@dalyanalytics.com> \[copyright holder\]
