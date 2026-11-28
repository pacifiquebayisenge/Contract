<template>
	<section class="moments" aria-label="Secret missions">
		<header class="moment-header">
			<h1>Secret missions</h1>
			<button v-if="!composing" type="button" class="moment-action" :disabled="!userStore.partnerProfile || saving" @click="composing = true">Give a mission</button>
		</header>
		<n-drawer v-model:show="composing" placement="bottom" height="min(65rem, 85dvh)" :mask-closable="!saving" :close-on-esc="!saving" style="border-radius: 1.75rem 1.75rem 0 0">
			<n-drawer-content title="Secret missions" :closable="!saving" :native-scrollbar="false">
				<form class="moment-card moment-form" @submit.prevent="createMoment">
			<label>Your hint <input v-model.trim="draft.title" maxlength="100" required /></label>
			<label>Secret explanation <textarea v-model.trim="draft.detail" rows="4" required maxlength="3000" /></label>
			<div class="moment-tools">
				<button class="moment-action" type="submit" :disabled="saving">{{ saving ? 'Saving…' : 'Send mission' }}</button>
				<button class="moment-action" type="button" :disabled="saving" @click="composing = false">Cancel</button>
			</div>
		
					<p v-if="error" role="alert">{{ error }}</p>
				</form>
			</n-drawer-content>
		</n-drawer>
		<p v-if="error && !composing" role="alert">{{ error }}</p>
		<p v-if="loading" role="status">Loading…</p>
		<p v-else-if="!items.length && !error">No secret missions yet.</p>
		<div v-if="items.length || error" class="moment-tools">
			<button type="button" class="moment-action" :disabled="loading || saving" @click="load()">Refresh</button>
			
		</div>
		<article v-for="item in visibleItems" :key="item.id" class="moment-card">
			<h2>{{ item.title }}</h2>
			<p v-if="item.author === userId && !item.partner_photo" class="moment-status">Waiting for a photo response.</p>
			<img v-if="item.partner_photo" :src="item.partner_photo" alt="Mission response" loading="lazy" />
			<label v-if="canRespond(item)" class="moment-action moment-upload">
				Respond with a photo
				<input type="file" accept="image/*" :disabled="saving" @change="submitPhoto(item.id, $event)" />
			</label>
			<details v-if="item.detail !== null">
				<summary>{{ item.author === userId ? 'Read your explanation' : 'Reveal the explanation' }}</summary>
				<p class="moment-text">{{ item.detail }}</p>
			</details>
		</article>
		<button v-if="hasMore" class="moment-action" type="button" :disabled="loading || saving" @click="load(true)">Show older</button>
	</section>
</template>

<script setup lang="ts">
const {
	userStore, items, visibleItems, composing, draft, error, loading, saving, hasMore, load, createMoment, userId, canRespond, submitPhoto,
} = usePartnerMoments('mission')
</script>

<style scoped src="~/assets/css/partner-moments.css"></style>
