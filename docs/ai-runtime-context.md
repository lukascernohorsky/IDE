# Ollama runtime context

Select a model in Local AI Chat and click **Refresh runtime (/api/ps)**.
This is one explicit asynchronous GET of the configured Ollama chat URL's
same origin and path prefix, replacing the exact final `/api/chat` with
`/api/ps`. No alternative endpoints are probed. Only the exact selected
model identity is matched; aliases and case are not inferred. No prompt,
editor contents or chat history are sent, and no model is loaded.

**Configured tokens** is the local context estimation target, not a measured
or requested server window. **Runtime context** separately reports the last
successful observation: a token count, loaded but not reported, or selected
model not loaded. A failed refresh retains the last observation for the
unchanged selection and gives a failure status. Changing configuration or
workspace invalidates it, including changes while a refresh is pending.
Stop cancels the observation; a late result cannot replace it. Closing the
chat clears its session observation. No automatic server polling occurs.

This information is not a measurement of current token usage, does not change
the configured target or reserve, and does not change generation parameters.
It remains a point-in-time observation until refreshed, not a guarantee of
future capacity. The action is unavailable with llama.cpp or older libai
builds without runtime-context support. The IDE's AI-disabled build has no
AI interface or libai dependency.

The local HTTP regression fixture tests exact model identity, reported,
unreported and unloaded states and malformed responses. Actual Tk fixture
tests cover explicit refresh, failure retention, stale workspace/selection
invalidation and disabled llama.cpp control. No real Ollama server is needed.
