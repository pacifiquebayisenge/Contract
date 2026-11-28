import type { Database } from '~/types/supabase.types'
import { useUserStore } from '~/stores/user'

export function usePartnerMoments(kind: 'letter' | 'joke' | 'mission' | 'photos') {
	type Moment = Database['public']['Functions']['list_partner_moments']['Returns'][number]
	const client = useSupabaseClient<Database>()
	const userStore = useUserStore()
	const user = useSupabaseUser()
	const route = useRoute()
	const router = useRouter()
	const userId = computed(() => user.value?.sub)
	const items = ref<Moment[]>([])
	const highlighted = ref<string | null>(null)
	const focusedId = computed(() => typeof route.query.item === 'string' ? route.query.item : null)
	const visibleItems = computed(() => highlighted.value
		? [...items.value].sort((a, b) => Number(b.id === highlighted.value) - Number(a.id === highlighted.value))
		: items.value)
	const composing = ref(false)
	watch(() => route.query.compose, (value) => {
		if (value !== '1') return
		composing.value = true
		void router.replace({ query: { ...route.query, compose: undefined } })
	}, { immediate: true })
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
				p_kind: kind,
				...(!older && focusedId.value ? { p_focus: focusedId.value } : {}),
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
		const opens = kind === 'letter' ? new Date(draft.unlockAt) : null
		if (opens && !(opens.getTime() > Date.now())) {
			error.value = 'Choose a future opening date.'
			return
		}
		saving.value = true
		error.value = ''
		try {
			const { data: id, error: failure } = await client.rpc('create_partner_moment', {
				p_partner: partner,
				p_kind: kind,
				p_title: draft.title,
				p_detail: draft.detail || null,
				p_unlock_at: opens?.toISOString() ?? null,
			})
			if (failure) throw failure
			if (id) notifyMoment(id, 'created')
			composing.value = false
			Object.assign(draft, { title: '', detail: '', unlockAt: '' })
			await load()
			highlighted.value = id
		} catch {
			error.value = 'Could not save. Check your fields and try again.'
		} finally {
			saving.value = false
		}
	}

	function canRespond(item: Moment) {
		return kind === 'mission'
			? item.partner === userId.value && !item.partner_photo
			: kind === 'photos' && ((item.author === userId.value && !item.author_photo)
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
			notifyMoment(id, 'responded')
			await load()
		} catch {
			error.value = 'Could not save that photo. Try a JPEG or PNG.'
		} finally {
			saving.value = false
		}
	}

	function notifyMoment(id: string, action: 'created' | 'responded') {
		void $fetch('/api/send-notification', { method: 'POST', body: { momentId: id, momentAction: action } })
			.catch((cause) => console.error('Could not send moment notification:', cause))
	}

	function surprise() {
		const candidates = items.value.filter((item) => item.id !== highlighted.value)
		highlighted.value = candidates[Math.floor(Math.random() * candidates.length)]?.id ?? items.value[0]?.id ?? null
	}

	watch([userId, focusedId], () => {
		items.value = []
		hasMore.value = false
		highlighted.value = focusedId.value
		if (focusedId.value) composing.value = false
		Object.assign(draft, { title: '', detail: '', unlockAt: '' })
		void load()
	}, { immediate: true })
	return { userStore, userId, highlighted, items, visibleItems, composing, draft, error, loading, saving, hasMore, formatOpening, name, load, createMoment, canRespond, submitPhoto, surprise }
}
