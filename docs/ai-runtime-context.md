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

## Model context information

**Model context (/api/show)** is a separate explicit request for the
currently selected Ollama model. It uses the same validated chat origin
and path prefix, replacing the final `/api/chat` with `/api/show`.
The POST contains only the exact selected model ID and `verbose:false`;
it sends no chat messages, editor text, configured token target or reserve.
No model is loaded and no follow-up request is automatically started.

The model maximum is the architecture context limit reported by the model's
metadata; the serving limit is the separately reported per-request hint.
Neither is the active allocation reported by `/api/ps`, and neither is a
token-usage measurement or a guarantee of available memory. Missing or zero
values are displayed as **not reported**, not guessed. The local configured
token target, generation options and context planning remain unchanged.
A model refresh does not replace the previous runtime observation. Failure
retains the last model observation for the unchanged selection; config or
workspace edits, cancellation and closing the chat invalidate stale results.
The button is unavailable for llama.cpp or libai without model-context
support. No automatic server requests are added.

The local HTTP regression fixture tests exact model identity, reported,
unreported and unloaded states and malformed responses. Actual Tk fixture
tests cover explicit runtime and model refresh, independence of observations, failure retention, stale workspace/selection
invalidation, cancellation and disabled llama.cpp controls. No real Ollama server is needed.

## Typed non-content response metadata

With the standalone libai text-metadata interface, Ollama
`message.thinking` and llama.cpp `delta.reasoning_content` are treated as
separate typed metadata, not visible assistant text. The IDE displays and
keeps only provider content events in conversation history, including when
metadata and content arrive in the same frame. Metadata-only responses
without visible content and malformed metadata frames fail protocol checks;
they do not add a completed assistant turn. This does not censor text
inside an ordinary `content` field or request reasoning from the server.
There are no additional requests or settings changes.
