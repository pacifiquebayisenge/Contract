<template>
	<section class="violation-inbox" aria-label="Inbox activity">
		<p v-if="loading" role="status">Loading activity…</p>
		<div v-else-if="errorMessage" role="alert">
			<p>{{ errorMessage }}</p>
			<n-button text @click="$emit('retry')">Try again</n-button>
		</div>
		<template v-else>
			<p v-if="focusedId && !focusedActivity">This activity is no longer available.</p>
			<p v-if="!activities.length">No activity yet.</p>
			<ol v-else class="activity-list">
				<li
					v-for="item in activities"
					:key="`${item.kind}-${item.id}`"
					class="activity-item"
					:class="{ 'activity-item-highlighted': isFocused(item), 'activity-item-unread': isUnread(item) }"
				>
					<div class="activity-heading">
						<button v-if="item.kind === 'reward' || isUnread(item)" type="button" class="activity-read"
							:aria-expanded="item.kind === 'reward' ? expandedRewards.has(item.id) : undefined"
							@click="openActivity(item)">
							<span v-if="isUnread(item)" class="activity-dot" aria-hidden="true"></span>
							<strong>{{ item.title }}</strong>
							<span v-if="item.kind === 'reward'" class="reward-chevron" aria-hidden="true">⌄</span>
							<span v-else class="sr-only">Mark as read</span>
						</button>
						<strong v-else>{{ item.title }}</strong>
						<span
							v-if="item.amount !== null"
							class="activity-cost"
							:class="{
								'activity-reward': item.amount > 0,
								'activity-contract': item.kind === 'contract',
							}"
						>
							{{ item.amount > 0 ? `+${item.amount}` : item.amount }}
						</span>
					</div>
					<div class="activity-meta">
						<span v-if="item.actorId">{{ firstName(item.actorId) }}</span>
						<span v-if="item.targetId">→ {{ firstName(item.targetId) }}</span>
						<time v-if="item.createdAt" :datetime="item.createdAt">{{ shortDate.format(new Date(item.createdAt)) }}</time>
					</div>
					<p v-if="item.kind === 'reward' && expandedRewards.has(item.id)" class="reward-description">
						{{ item.description?.trim() ? item.description : 'No message.' }}
					</p>
				</li>
			</ol>
		</template>
	</section>
</template>

<script setup lang="ts">
import type { Activity } from '~/composables/useActivityInbox'

const props = defineProps<{
	focusedId: string | null
	focusedActivity?: Activity
	activities: Activity[]
	loading: boolean
	errorMessage: string
	isFocused: (item: Activity) => boolean
	isUnread: (item: Activity) => boolean
}>()
const emit = defineEmits<{ read: [item: Activity]; retry: [] }>()

const expandedRewards = ref(new Set<string>())
watch(() => props.focusedActivity?.kind === 'reward' ? props.focusedActivity.id : null, (id) => {
	if (id) expandedRewards.value.add(id)
}, { immediate: true })

function openActivity(item: Activity) {
	if (item.kind === 'reward') {
		if (expandedRewards.value.has(item.id)) expandedRewards.value.delete(item.id)
		else expandedRewards.value.add(item.id)
	}
	emit('read', item)
}

const userStore = useUserStore()
const firstName = (id: string) => userStore.getProfileById(id)?.firstname?.trim() || 'Partner'
const shortDate = new Intl.DateTimeFormat('en-GB', {
	day: 'numeric',
	month: 'short',
	hour: '2-digit',
	minute: '2-digit',
	timeZone: 'Europe/Brussels',
})
</script>

<style scoped>
.violation-inbox {
	padding: 1rem 1.25rem 2rem;
}

.activity-list {
	display: grid;
	gap: 0.5rem;
}

.activity-item {
	padding: 0.75rem 0.9rem;
	border: 1px solid #e7e3ed;
	border-radius: 1rem;
	background: #fff;
	color: #525252;
}

.activity-item-highlighted {
	border-color: var(--theme-color);
	outline: 1px solid var(--theme-color);
}

.activity-heading {
	display: grid;
	grid-template-columns: minmax(0, 1fr) auto;
	gap: 0.25rem 0.75rem;
	margin-bottom: 0.35rem;
	color: #262626;
	overflow-wrap: anywhere;
}

.activity-meta {
	display: flex;
	flex-wrap: wrap;
	align-items: baseline;
	gap: 0.15rem 0.4rem;
	color: #64748b;
	font-size: 0.85em;
}

.activity-meta time {
	margin-inline-start: auto;
}

.activity-cost {
	font-variant-numeric: tabular-nums;
	color: #ee0b38;
	font-weight: 600;
}
.activity-reward {
	color: #55af7a;
}
.activity-contract {
	color: #cc5200;
}

.activity-item-unread { background: #f5f1fc; }
.activity-read { display: inline-flex; align-items: baseline; gap: 0.5rem; text-align: left; }
.activity-dot { width: 0.5rem; height: 0.5rem; flex: none; border-radius: 50%; background: #7956b3; }
.reward-chevron { color: #64748b; }
[aria-expanded="true"] .reward-chevron { transform: rotate(180deg); }
.reward-description {
	margin-top: 0.75rem;
	padding: 1rem 1.5rem;
	border-radius: 1rem;
	background: #0000000a;
	color: #555555;
	font-size: 1.3rem;
	font-weight: 600;
	white-space: pre-wrap;
	overflow-wrap: anywhere;
}
</style>
