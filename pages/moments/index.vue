<template>
	<section class="moments">
		<nav class="moment-tabs" aria-label="Moments">
			<NuxtLink v-for="tab in tabs" :key="tab.kind" :to="{ path: '/moments', query: { kind: tab.kind } }"
				:aria-current="kind === tab.kind ? 'page' : undefined">{{ tab.title }}</NuxtLink>
		</nav>
		<header class="moment-header">
			<h1>{{ currentTab.title }}</h1>
			<button type="button" class="moment-action" :disabled="!userStore.partnerProfile" @click="composing = !composing">
				{{ composing ? 'Close' : 'Create' }}
			</button>
		</header>

		<form v-if="composing" class="moment-card moment-form" @submit.prevent="createMoment">
			<label>{{ kind === 'mission' ? 'Hint' : kind === 'photos' ? 'Question' : 'Title' }}
				<input v-model.trim="draft.title" required maxlength="100" />
			</label>
			<label v-if="kind !== 'photos'">{{ detailLabel }}
				<textarea v-model.trim="draft.detail" required maxlength="3000" rows="4" />
			</label>
			<label v-if="kind === 'letter'">Open on
				<input v-model="draft.unlockAt" type="datetime-local" required />
			</label>
			<button class="moment-action" type="submit" :disabled="saving">{{ saving ? 'Saving…' : 'Save' }}</button>
		</form>

		<p v-if="error" role="alert">{{ error }}</p>
		<p v-if="loading" role="status">Loading…</p>
		<p v-else-if="!items.length && !error">Nothing here yet.</p>
		<div v-if="items.length" class="moment-tools">
			<button type="button" class="moment-action" :disabled="loading || saving" @click="load()">Refresh</button>
			<button v-if="kind === 'joke'" type="button" class="moment-action" @click="surprise">Surprise me</button>
		</div>

		<article v-for="item in visibleItems" :id="'moment-' + item.id" :key="item.id" class="moment-card">
			<h2>{{ item.title }}</h2>
			<template v-if="kind === 'letter'">
				<p v-if="item.detail === null">Sealed until {{ formatOpening(item.unlock_at) }}</p>
				<details v-else>
					<summary>Open letter</summary>
					<p class="moment-text">{{ item.detail }}</p>
				</details>
			</template>
			<p v-else-if="kind === 'joke'" class="moment-text">{{ item.detail }}</p>
			<template v-else-if="kind === 'mission'">
				<img v-if="item.partner_photo" :src="item.partner_photo" alt="Mission response" loading="lazy" />
				<details v-if="item.detail !== null">
					<summary>Reveal the explanation</summary>
					<p class="moment-text">{{ item.detail }}</p>
				</details>
				<p v-if="item.author === userId && !item.partner_photo">Waiting for your partner’s photo.</p>
			</template>
			<template v-else>
				<div v-if="item.author_photo && item.partner_photo" class="moment-photos">
					<figure><img :src="item.author_photo" alt="" loading="lazy" /><figcaption>{{ name(item.author) }}</figcaption></figure>
					<figure><img :src="item.partner_photo" alt="" loading="lazy" /><figcaption>{{ name(item.partner) }}</figcaption></figure>
				</div>
				<p v-else-if="!canRespond(item)">Your photo is in. Waiting for your partner.</p>
			</template>
			<label v-if="canRespond(item)" class="moment-action moment-upload">
				{{ saving ? 'Saving…' : 'Add a photo' }}
				<input type="file" accept="image/*" :disabled="saving" @change="submitPhoto(item.id, $event)" />
			</label>
		</article>
		<button v-if="hasMore" class="moment-action" type="button" :disabled="loading || saving" @click="load(true)">Show older</button>
	</section>
</template>

<script setup lang="ts">
import type { Database } from '~/types/supabase.types'
import { useUserStore } from '~/stores/user'

const tabs = [
	{ kind: 'letter', title: 'Open later' },
	{ kind: 'joke', title: 'Inside jokes' },
	{ kind: 'mission', title: 'Secret mission' },
	{ kind: 'photos', title: 'Two perspectives' },
] as const

type Moment = Database['public']['Functions']['list_partner_moments']['Returns'][number]
const client = useSupabaseClient<Database>()
const userStore = useUserStore()
const user = useSupabaseUser()
const route = useRoute()
const userId = computed(() => user.value?.sub)
const currentTab = computed(() => tabs.find((tab) => tab.kind === route.query.kind) ?? tabs[0])
const kind = computed(() => currentTab.value.kind)
const detailLabel = computed(() => ({ letter: 'Letter', joke: 'Story', mission: 'Secret explanation', photos: '' })[kind.value])
const items = ref<Moment[]>([])
const highlighted = ref<string | null>(null)
const visibleItems = computed(() => highlighted.value
	? [...items.value].sort((a, b) => Number(b.id === highlighted.value) - Number(a.id === highlighted.value))
	: items.value)
const composing = ref(false)
const draft = reactive({ title: '', detail: '', unlockAt: '' })
const error = ref('')
const loading = ref(false)
const saving = ref(false)
const hasMore = ref(false)
const openingFormat = new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeStyle: 'short' })
let requestId = 0

function formatOpening(value: string | null) {
	return value ? openingFormat.format(new Date(value)) : ''
}

function name(id: string) {
	return userStore.getProfileById(id)?.firstname || (id === userId.value ? 'You' : 'Partner')
}

async function load(older = false) {
	const request = ++requestId
	if (!userId.value) {
		loading.value = false
		return
	}
	const last = older ? items.value.at(-1) : undefined
	loading.value = true
	error.value = ''
	try {
		const { data, error: failure } = await client.rpc('list_partner_moments', {
			p_kind: kind.value,
			...(last ? { p_before: last.created_at, p_before_id: last.id } : {}),
		})
		if (failure) throw failure
		if (request !== requestId) return
		items.value = older ? [...items.value, ...data] : data
		hasMore.value = data.length === 10
	} catch {
		if (request === requestId) error.value = 'Could not load these moments. Try refreshing.'
	} finally {
		if (request === requestId) loading.value = false
	}
}

async function createMoment() {
	const partner = userStore.partnerProfile?.id
	if (!partner || saving.value) return
	const selected = kind.value
	const opens = selected === 'letter' ? new Date(draft.unlockAt) : null
	if (opens && !(opens.getTime() > Date.now())) {
		error.value = 'Choose a future opening date.'
		return
	}
	saving.value = true
	error.value = ''
	try {
		const { data: id, error: failure } = await client.rpc('create_partner_moment', {
			p_partner: partner,
			p_kind: selected,
			p_title: draft.title,
			p_detail: draft.detail || null,
			p_unlock_at: opens?.toISOString() ?? null,
		})
		if (failure) throw failure
		if (kind.value === selected) {
			composing.value = false
			Object.assign(draft, { title: '', detail: '', unlockAt: '' })
			await load()
			highlighted.value = id
		}
	} catch {
		error.value = 'Could not save. Check your fields and try again.'
	} finally {
		saving.value = false
	}
}

function canRespond(item: Moment) {
	return kind.value === 'mission'
		? item.partner === userId.value && !item.partner_photo
		: kind.value === 'photos' && ((item.author === userId.value && !item.author_photo)
			|| (item.partner === userId.value && !item.partner_photo))
}

async function compressPhoto(file: File) {
	const url = URL.createObjectURL(file)
	try {
		const image = new Image()
		image.src = url
		await image.decode()
		const ratio = Math.min(1, 960 / Math.max(image.width, image.height))
		const canvas = document.createElement('canvas')
		canvas.width = Math.max(1, Math.round(image.width * ratio))
		canvas.height = Math.max(1, Math.round(image.height * ratio))
		const context = canvas.getContext('2d')
		if (!context) throw new Error('Image processing unavailable')
		context.drawImage(image, 0, 0, canvas.width, canvas.height)
		for (const quality of [0.75, 0.55, 0.35, 0.2]) {
			const photo = canvas.toDataURL('image/jpeg', quality)
			if (photo.startsWith('data:image/jpeg;base64,') && photo.length <= 240_000) return photo
		}
		throw new Error('Photo too large')
	} finally {
		URL.revokeObjectURL(url)
	}
}

async function submitPhoto(id: string, event: Event) {
	const input = event.target as HTMLInputElement
	const file = input.files?.[0]
	input.value = ''
	if (!file || saving.value) return
	saving.value = true
	error.value = ''
	try {
		const photo = await compressPhoto(file)
		const { error: failure } = await client.rpc('submit_partner_moment_photo', { p_id: id, p_photo: photo })
		if (failure) throw failure
		await load()
	} catch {
		error.value = 'Could not save that photo. Try a JPEG or PNG.'
	} finally {
		saving.value = false
	}
}

function surprise() {
	const candidates = items.value.filter((item) => item.id !== highlighted.value)
	highlighted.value = candidates[Math.floor(Math.random() * candidates.length)]?.id ?? items.value[0]?.id ?? null
}

watch([kind, userId], () => {
	items.value = []
	hasMore.value = false
	highlighted.value = null
	composing.value = false
	Object.assign(draft, { title: '', detail: '', unlockAt: '' })
	void load()
}, { immediate: true })
</script>

<style scoped>
.moments {
	height: 100%;
	max-width: 49rem;
	margin: auto;
	padding: 0.5rem 0.35rem 10rem;
	overflow-y: auto;
	display: grid;
	align-content: start;
	gap: 1rem;
	color: #453e52;
}
.moment-tabs, .moment-header, .moment-tools { display: flex; flex-wrap: wrap; gap: 0.6rem; align-items: center; }
.moment-header { justify-content: space-between; }
.moment-header h1 { font-size: 1.75rem; font-weight: 800; }
.moment-tabs a, .moment-action {
	border-radius: 0.8rem;
	padding: 0.55rem 0.8rem;
	background: #efe9f7;
	color: #574271;
	font-weight: 700;
}
.moment-tabs a[aria-current="page"], .moment-action { background: #e5d8f4; }
.moment-action:disabled { opacity: 0.55; }
.moment-card {
	display: grid;
	gap: 0.65rem;
	min-width: 0;
	padding: 1.1rem;
	border: 1px solid #e3daee;
	border-radius: 1.25rem;
	background: #fff;
}
.moment-card h2 { font-size: 1.25rem; font-weight: 800; overflow-wrap: anywhere; }
.moment-card summary { cursor: pointer; font-weight: 700; }
.moment-text { white-space: pre-wrap; overflow-wrap: anywhere; }
.moment-form label { display: grid; gap: 0.3rem; font-weight: 600; }
.moment-form input, .moment-form textarea {
	width: 100%;
	min-width: 0;
	padding: 0.6rem;
	border: 1px solid #e3daee;
	border-radius: 0.65rem;
	background: #f7f3fb;
}
.moment-photos { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 0.65rem; }
.moment-card img { width: 100%; border-radius: 0.8rem; object-fit: contain; }
.moment-photos figcaption { font-weight: 700; }
.moment-upload { justify-self: start; cursor: pointer; }
.moment-upload input { display: block; max-width: 100%; }
</style>
