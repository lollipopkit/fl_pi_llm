// Providers and models, as pi-ai has them.
//
// The built-in catalog is pi-ai's own. Custom providers are endpoints the user
// adds: their models are listed from `{baseUrl}/models` and enriched with
// OpenRouter-shaped metadata, the way lollipopkit/pi-models-metadata does it.
//
// Credentials never live here. pi-ai asks its `CredentialStore`, and this one
// asks the host, which keeps them in the platform's keychain:
//
//   auth.read   {providerId}          -> Credential | null
//   auth.list   {}                    -> [{providerId, type}]
//   auth.write  {providerId, credential}
//   auth.delete {providerId}
//
// Model lists fetched from the network are cached beside the chats
// (`__host.cache*`, see db.js), under `models/<provider>`.
import { createProvider, getSupportedThinkingLevels } from '@earendil-works/pi-ai';
import { anthropicMessagesApi } from '@earendil-works/pi-ai/api/anthropic-messages.lazy';
import { googleGenerativeAIApi } from '@earendil-works/pi-ai/api/google-generative-ai.lazy';
import { openAICompletionsApi } from '@earendil-works/pi-ai/api/openai-completions.lazy';
import { openAIResponsesApi } from '@earendil-works/pi-ai/api/openai-responses.lazy';
import { builtinModels } from '@earendil-works/pi-ai/providers/all';

const host = globalThis.__host;
const call = async (name, payload) => JSON.parse(await host.call(name, JSON.stringify(payload)));

/** The APIs a custom provider may speak. */
export const CUSTOM_APIS = {
  'openai-completions': openAICompletionsApi,
  'openai-responses': openAIResponsesApi,
  'anthropic-messages': anthropicMessagesApi,
  'google-generative-ai': googleGenerativeAIApi,
};

/**
 * Built-in providers that cannot work here.
 *
 * `openai-codex` and `github-copilot` are left out for their auth, a login
 * that only exists under Node: a ChatGPT login, and Copilot's OAuth. A
 * Copilot key is the short-lived token that login hands out, sent as is to
 * the individual plan's endpoint: it stops working within the hour. Vertex
 * takes a Google Cloud API key, and what else it needs (the project and
 * location) is stored beside the key, as the credential's variables.
 *
 * `amazon-bedrock` is left out for its API, not its auth: it is the AWS
 * SDK, which is Node-only, and the bundle here cannot load it.
 */
const UNAVAILABLE = new Set(['amazon-bedrock', 'github-copilot', 'openai-codex']);

const credentials = {
  read: async (providerId) => (await call('auth.read', { providerId })) ?? undefined,
  list: async () => call('auth.list', {}),
  modify: async (providerId, fn) => {
    const next = await fn((await call('auth.read', { providerId })) ?? undefined);
    if (next === undefined) await call('auth.delete', { providerId });
    else await call('auth.write', { providerId, credential: next });
    return next;
  },
  delete: async (providerId) => { await call('auth.delete', { providerId }); },
};

/** Custom provider specs by id, so they can be told from built-in ones. */
const customSpecs = new Map();
export const customIds = { has: (id) => customSpecs.has(id) };

const modelsStore = {
  key: (id) => `models/${id}`,
  async read(id) {
    const text = host.cacheGet(this.key(id));
    if (text == null) return undefined;
    let entry;
    try { entry = JSON.parse(text); } catch { return undefined; }
    // A custom provider's list belongs to the endpoint it was fetched from:
    // its models carry that baseUrl and headers.
    const spec = customSpecs.get(id);
    if (spec && entry?.endpoint !== endpointKey(spec)) return undefined;
    return entry;
  },
  async write(id, entry) {
    const spec = customSpecs.get(id);
    host.cacheSet(this.key(id), JSON.stringify(spec ? { ...entry, endpoint: endpointKey(spec) } : entry));
  },
  async delete(id) {
    host.cacheSet(this.key(id), null);
  },
};

/**
 * The environment is the host's: a provider without a stored key finds it
 * there, under the variable pi-ai names for it (`OPENAI_API_KEY`...). No
 * files: the ones pi-ai reads under Node are not this app's.
 */
const authContext = {
  env: async (name) => (await call('env.get', { name })) ?? undefined,
  fileExists: async () => false,
};

/**
 * A provider's own auth may drop the variables stored with its key
 * (`GOOGLE_CLOUD_PROJECT`, `AWS_REGION`...): the endpoint reads them itself,
 * and only some of them come back out. They are put back here, where the
 * credential is still in hand, so that every provider sees what was stored
 * with its key.
 */
function carriesItsVariables(provider) {
  const auth = provider.auth?.apiKey;
  const resolve = auth?.resolve;
  if (!resolve) return;
  auth.resolve = async (args) => {
    const resolved = await resolve.call(auth, args);
    const vars = args.credential?.env;
    if (!resolved || !vars) return resolved;
    return { ...resolved, env: { ...vars, ...(resolved.env ?? {}) } };
  };
}

export const models = builtinModels({ credentials, modelsStore, authContext });
for (const p of [...models.getProviders()]) {
  if (UNAVAILABLE.has(p.id)) models.deleteProvider(p.id);
  else carriesItsVariables(p);
}

/**
 * The providers the host sees: pi-ai's catalog, and the custom ones.
 *
 * A built-in provider with no model to chat with is left out (a provider of
 * classifiers only, say): the host would show it as an empty row. A custom
 * provider is always there — the user added it, and its models are what its
 * endpoint lists.
 */
export const listedProviders = () =>
  models.getProviders().filter((p) => p.getModels().length > 0 || customIds.has(p.id));

// ---------------------------------------------------------------------------
// Custom providers

/** The APIs whose endpoints list their models at `{baseUrl}/models`. */
const LISTING_APIS = new Set(['openai-completions', 'openai-responses']);

/**
 * What a custom provider's cached model list depends on: its endpoint, and
 * how a listed model is made into one ([toModel]; raise it when that
 * changes, so a list cached by an older version is fetched again).
 */
const MODEL_SHAPE = 2;
const endpointKey = (spec) => JSON.stringify([MODEL_SHAPE, spec.api, spec.baseUrl, spec.headers ?? null]);

/**
 * Listed models that cannot chat. Metadata decides when there is some; the
 * ids are the fallback.
 */
const NOT_CHAT = /(^|[-_/.])(embed(ding)?s?|tts|whisper|transcribe|dall-e|moderation|rerank(er)?)([-_/.:]|\d|$)/i;
const canChat = (listed, meta) => {
  const out = meta?.architecture?.output_modalities;
  if (Array.isArray(out)) return out.includes('text');
  return !NOT_CHAT.test(listed.id);
};

const METADATA_URL = 'https://ormc.lollipopkit.com/models-data.json';
const PRICE_SCALE = 1_000_000;
/**
 * How long a listing waits for the metadata, which only describes what the
 * endpoint listed: a host that cannot reach it lists by ids instead.
 */
const METADATA_TIMEOUT_MS = 5000;
/** After a failed download, how long listings go without one. */
const METADATA_RETRY_MS = 10 * 60 * 1000;

let metadataIndex;
let metadataRetryAt = 0;
async function metadata(signal) {
  if (metadataIndex) return metadataIndex;
  if (Date.now() < metadataRetryAt) throw new Error('metadata: failed recently');
  try {
    metadataIndex = await downloadMetadata(signal);
  } catch (e) {
    if (!signal?.aborted) metadataRetryAt = Date.now() + METADATA_RETRY_MS;
    throw e;
  }
  return metadataIndex;
}

async function downloadMetadata(signal) {
  const timeout = AbortSignal.timeout(METADATA_TIMEOUT_MS);
  const res = await fetch(METADATA_URL, { signal: signal ? AbortSignal.any([signal, timeout]) : timeout });
  if (!res.ok) throw new Error(`metadata: HTTP ${res.status}`);
  const body = await res.json();
  const list = Array.isArray(body?.data) ? body.data : Array.isArray(body) ? body : [];
  const byId = new Map();
  const byNorm = new Map();
  const buckets = new Map();
  for (const m of list) {
    if (typeof m?.id !== 'string') continue;
    byId.set(m.id, m);
    byNorm.set(norm(m.id), m);
    const base = norm(basename(m.id));
    buckets.set(base, [...(buckets.get(base) ?? []), m]);
  }
  const byBase = new Map();
  for (const [k, v] of buckets) if (v.length === 1) byBase.set(k, v[0]);
  return { byId, byNorm, byBase };
}

const norm = (id) => id.trim().toLowerCase();
const basename = (id) => id.split('/').at(-1) || id;
const price = (v) => {
  const n = Number.parseFloat(v ?? '');
  return Number.isFinite(n) ? n * PRICE_SCALE : 0;
};

function findMetadata(id, index) {
  return index.byId.get(id) ?? index.byNorm.get(norm(id)) ?? (id.includes('/') ? undefined : index.byBase.get(norm(id)));
}

function toModel(spec, listed, meta) {
  const src = meta ?? listed;
  const params = src.supported_parameters;
  // The model server's own (vLLM and SGLang: `max_model_len`) wins over the
  // metadata: that is what the model can take, and a server started with less
  // refuses every request that asks for more than it has.
  const contextWindow = count(listed.max_model_len) ?? count(src.top_provider?.context_length)
    ?? count(src.context_length) ?? 128000;
  return {
    id: listed.id,
    name: meta?.name ?? listed.name ?? basename(listed.id),
    api: spec.api,
    provider: spec.id,
    baseUrl: spec.baseUrl,
    reasoning: params?.some?.((p) => p === 'reasoning' || p === 'reasoning_effort') ?? false,
    // Unknown capabilities are the endpoint's to refuse: without metadata, an
    // image is sent rather than silently dropped.
    input: src.architecture?.input_modalities
      ? (src.architecture.input_modalities.includes('image') ? ['text', 'image'] : ['text'])
      : ['text', 'image'],
    cost: {
      input: price(src.pricing?.prompt),
      output: price(src.pricing?.completion),
      cacheRead: price(src.pricing?.input_cache_read),
      cacheWrite: price(src.pricing?.input_cache_write),
    },
    contextWindow,
    maxTokens: outputLimit(src.top_provider?.max_completion_tokens, contextWindow),
  };
}

/** Keeps only string entries from a plain headers object; null if empty. */
function stringHeaders(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return undefined;
  const out = {};
  for (const [k, v] of Object.entries(raw)) {
    if (typeof v !== 'string') continue;
    for (const existing of Object.keys(out)) {
      if (existing.toLowerCase() === k.toLowerCase()) delete out[existing];
    }
    out[k] = v;
  }
  return Object.keys(out).length > 0 ? out : undefined;
}

/** Case-insensitively merges [base] and [override], with [override] winning. */
function mergeHeaderMaps(base, override) {
  const b = stringHeaders(base);
  const o = stringHeaders(override);
  if (!b) return o;
  if (!o) return b;
  const out = { ...b };
  for (const [k, v] of Object.entries(o)) {
    for (const existing of Object.keys(out)) {
      if (existing.toLowerCase() === k.toLowerCase()) delete out[existing];
    }
    out[k] = v;
  }
  return out;
}

/** [n] if it is a positive whole number, as a listing or the metadata may not give. */
const count = (n) => (Number.isSafeInteger(n) && n > 0 ? n : undefined);

/** The most output asked of a custom endpoint's model per request. */
const MAX_OUTPUT = 65536;

/**
 * The output limit a custom endpoint's model is asked for. The metadata is
 * another provider's (OpenRouter's) word for the model, not this endpoint's:
 * one that lists 943718 for a model this endpoint caps far lower makes every
 * request a 400, and pi also keeps that much of the context free for the
 * answer, so a limit near the window leaves none for the conversation.
 */
function outputLimit(listed, contextWindow) {
  const n = count(listed) ?? 16384;
  // The 1024 floor never outgrows a window too small for it.
  return Math.max(1, Math.min(Math.max(1024, Math.min(n, MAX_OUTPUT)), Math.floor(contextWindow / 4)));
}

/** Recursively sorts object keys and omits `undefined` for stable comparisons. */
function canonical(v) {
  if (Array.isArray(v)) return v.map(canonical);
  if (v && typeof v === 'object') {
    const out = Object.create(null);
    for (const k of Object.keys(v).sort()) {
      if (v[k] !== undefined) out[k] = canonical(v[k]);
    }
    return out;
  }
  return v;
}

function specFingerprint(s) {
  return JSON.stringify(canonical({
    ...s,
    name: s.name ?? s.id,
    headers: stringHeaders(s.headers),
    models: s.models ?? [],
  }));
}

/**
 * Registers (or replaces) the user's custom providers.
 *
 * Spec: `{id, name, api, baseUrl, headers?, models?: [{id, name?, ...}]}`.
 * An OpenAI-compatible endpoint also lists its models at `{baseUrl}/models`
 * on refresh; `models` are kept beside that list, for ids it lacks. Other
 * APIs have only `models`.
 */
export function setCustomProviders(specs) {
  // All checked first: a bad one leaves the providers as they were.
  const next = new Map();
  for (const spec of specs) {
    if (!spec.id) throw new Error('A custom provider needs an id');
    const normalized = normalize(spec);
    next.set(normalized.id, normalized);
  }
  for (const id of [...customSpecs.keys()]) {
    if (next.has(id)) continue;
    customSpecs.delete(id);
    models.deleteProvider(id);
    modelsStore.delete(id).catch(() => {});
  }
  for (const [id, s] of next) {
    const prev = customSpecs.get(id);
    // Preserve unchanged providers so re-applying the list (e.g. adding an
    // unrelated provider or a sync debounce) neither aborts in-flight auth
    // resolutions nor drops their cached dynamic model list.
    if (prev && specFingerprint(prev) === specFingerprint(s)) continue;
    const { baseUrl } = s;
    const api = CUSTOM_APIS[s.api];
    const fixed = (s.models ?? []).map((m) => toModel(s, { ...m, id: m.id }, undefined));
    customSpecs.set(id, s);
    models.setProvider(createProvider({
      id: s.id,
      name: s.name ?? s.id,
      baseUrl,
      auth: {
        apiKey: {
          name: s.name ?? s.id,
          resolve: async ({ credential }) => {
            // Abort if the provider was replaced or removed while credentials
            // were being read so new secrets are never paired with an old URL.
            if (customSpecs.get(s.id) !== s) {
              throw new Error(`Provider ${s.id} configuration changed`);
            }
            // Merge spec.headers and credential.headers in one place (with
            // credential.headers winning) so chat and model-listing requests
            // always apply identical precedence. Returning `baseUrl` pins any
            // in-flight request with a cached model to this spec's endpoint.
            const headers = mergeHeaderMaps(s.headers, credential?.headers);
            return {
              auth: {
                baseUrl,
                ...(credential?.key ? { apiKey: credential.key } : {}),
                ...(headers ? { headers } : {}),
              },
              ...(credential?.env ? { env: credential.env } : {}),
            };
          },
        },
      },
      models: fixed,
      ...(LISTING_APIS.has(s.api)
        ? {
            fetchModels: async ({ signal }) => {
              // pi-ai's resolveRefreshCredential strips extra fields like
              // `headers`, keeping only `{type, key, env}`; reread once so key
              // and headers come from the same credential snapshot.
              const stored = await credentials.read(s.id);
              if (customSpecs.get(s.id) !== s) {
                throw new Error(`Provider ${s.id} configuration changed`);
              }
              return listModels(
                s,
                stored?.type === 'api_key' ? stored : undefined,
                signal,
              );
            },
          }
        : {}),
      api: api(),
    }));
  }
}

function normalize(spec) {
  if (!CUSTOM_APIS[spec.api]) throw new Error(`Unsupported api: ${spec.api}`);
  if (!spec.baseUrl) throw new Error('A custom provider needs a baseUrl');
  return { ...spec, baseUrl: spec.baseUrl.replace(/\/+$/, '') };
}

/**
 * The models an endpoint lists, without registering it: for a provider
 * still being set up.
 */
export async function probeModels(spec, credential) {
  const s = normalize({ ...spec, id: spec.id ?? '' });
  if (!LISTING_APIS.has(s.api)) throw new Error(`${s.api} endpoints do not list their models`);
  return (await listModels(s, credential)).map(modelInfo);
}

/** `GET {baseUrl}/models` of an OpenAI-compatible endpoint, as pi-ai models. */
async function listModels(spec, credential, signal) {
  // Built via Headers.set() so case-insensitive names override rather than
  // concatenate (e.g. a custom Authorization replaces the default Bearer header,
  // matching OpenAI/Anthropic SDK precedence on chat requests).
  const headers = new Headers({ accept: 'application/json' });
  if (credential?.key) headers.set('authorization', `Bearer ${credential.key}`);
  for (const [k, v] of Object.entries(mergeHeaderMaps(spec.headers, credential?.headers) ?? {})) {
    headers.set(k, v);
  }
  const res = await fetch(`${spec.baseUrl}/models`, { headers, signal });
  if (!res.ok) throw new Error(`${spec.baseUrl}/models: HTTP ${res.status}`);
  const body = await res.json();
  // OpenAI's `{data}`; some servers answer `{models}` or a bare array.
  const raw = Array.isArray(body?.data) ? body.data : Array.isArray(body?.models) ? body.models : Array.isArray(body) ? body : [];
  const listed = raw.filter((m) => typeof m?.id === 'string');
  let index;
  try { index = await metadata(signal); } catch { index = undefined; }
  return listed
    .map((m) => [m, index && findMetadata(m.id, index)])
    .filter(([m, meta]) => canChat(m, meta))
    .map(([m, meta]) => toModel(spec, m, meta));
}

// ---------------------------------------------------------------------------
// What the host sees

/** A model as the host sees it: no functions, nothing provider-internal. */
export function modelInfo(m) {
  return {
    provider: m.provider,
    id: m.id,
    name: m.name,
    api: m.api,
    reasoning: !!m.reasoning,
    thinkingLevels: getSupportedThinkingLevels(m),
    input: m.input,
    contextWindow: m.contextWindow,
    maxTokens: m.maxTokens,
    cost: m.cost,
  };
}

export function providerInfo(p) {
  return {
    id: p.id,
    name: p.name ?? p.id,
    custom: customIds.has(p.id),
    baseUrl: p.baseUrl ?? null,
    auth: { apiKey: !!p.auth?.apiKey, oauth: !!p.auth?.oauth },
    models: p.getModels().map(modelInfo),
  };
}

/** The model a `{provider, id}` reference names. */
export function resolveModel(ref) {
  if (!ref?.provider || !ref?.id) throw new Error('A model is named by {provider, id}');
  const m = models.getModel(ref.provider, ref.id);
  if (m) return m;
  // A custom provider's model that its list does not have (yet): the user
  // typed an id. Take the provider's endpoint and API.
  const spec = customSpecs.get(ref.provider);
  if (spec) {
    return {
      id: ref.id, name: ref.id, api: spec.api, provider: spec.id, baseUrl: spec.baseUrl,
      reasoning: false, input: ['text', 'image'], cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
      contextWindow: 128000, maxTokens: 16384,
    };
  }
  throw new Error(`Unknown model: ${ref.provider}/${ref.id}`);
}
