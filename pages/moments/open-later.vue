<template>
	<section class="moments" aria-label="Open later">
		<header class="moment-header">
			<h1>Open later</h1>
			<button v-if="!composing" type="button" class="moment-action" :disabled="!userStore.partnerProfile || saving" @click="composing = true">Write a letter</button>
		</header>
		<n-drawer v-model:show="composing" placement="bottom" height="min(65rem, 85dvh)" :mask-closable="!saving" :close-on-esc="!saving" style="border-radius: 1.75rem 1.75rem 0 0">
			<n-drawer-content title="Open later" :closable="!saving" :native-scrollbar="false">
				<form class="moment-card moment-form" @submit.prevent="createMoment">
			<label>Title <input v-model.trim="draft.title" maxlength="100" required /></label>
			<label>Letter <textarea v-model.trim="draft.detail" rows="5" required maxlength="3000" /></label>
			<label>Open on <input v-model="draft.unlockAt" type="datetime-local" required /></label>
			<div class="moment-tools">
				<button class="moment-action" type="submit" :disabled="saving">{{ saving ? 'Saving…' : 'Seal letter' }}</button>
				<button class="moment-action" type="button" :disabled="saving" @click="composing = false">Cancel</button>
			</div>
		
					<p v-if="error" role="alert">{{ error }}</p>
				</form>
			</n-drawer-content>
		</n-drawer>
		<p v-if="error && !composing" role="alert">{{ error }}</p>
		<p v-if="loading" role="status">Loading…</p>
		<p v-else-if="!items.length && !error">No letters yet.</p>
		<div v-if="items.length || error" class="moment-tools">
			<button type="button" class="moment-action" :disabled="loading || saving" @click="load()">Refresh</button>
			
		</div>
		<article v-for="item in visibleItems" :key="item.id" class="moment-card">
			<h2>{{ item.title }}</h2>
			<p v-if="item.detail === null" class="moment-status">Sealed until {{ formatOpening(item.unlock_at) }}</p>
			<details v-else>
				<summary>{{ item.author === userId ? 'Read your letter' : 'Open letter' }}</summary>
				<p class="moment-text">{{ item.detail }}</p>
			</details>
		</article>
		<button v-if="hasMore" class="moment-action" type="button" :disabled="loading || saving" @click="load(true)">Show older</button>
	</section>
</template>

<script setup lang="ts">
const {
	userStore, items, visibleItems, composing, draft, error, loading, saving, hasMore, load, createMoment, userId, formatOpening,
} = usePartnerMoments('letter')
</script>

<style scoped src="~/assets/css/partner-moments.css"></style>
