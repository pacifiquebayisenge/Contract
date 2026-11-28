<template>
	<section class="moments" aria-label="Two perspectives">
		<header class="moment-header">
			<h1>Two perspectives</h1>
			<button v-if="!composing" type="button" class="moment-action" :disabled="!userStore.partnerProfile || saving" @click="composing = true">Ask a question</button>
		</header>
		<n-drawer v-model:show="composing" placement="bottom" height="min(65rem, 85dvh)" :mask-closable="!saving" :close-on-esc="!saving" style="border-radius: 1.75rem 1.75rem 0 0">
			<n-drawer-content title="Two perspectives" :closable="!saving" :native-scrollbar="false">
				<form class="moment-card moment-form" @submit.prevent="createMoment">
			<label>One question for both of you <input v-model.trim="draft.title" maxlength="100" required /></label>
			
			<div class="moment-tools">
				<button class="moment-action" type="submit" :disabled="saving">{{ saving ? 'Saving…' : 'Share question' }}</button>
				<button class="moment-action" type="button" :disabled="saving" @click="composing = false">Cancel</button>
			</div>
		
					<p v-if="error" role="alert">{{ error }}</p>
				</form>
			</n-drawer-content>
		</n-drawer>
		<p v-if="error && !composing" role="alert">{{ error }}</p>
		<p v-if="loading" role="status">Loading…</p>
		<p v-else-if="!items.length && !error">No questions yet.</p>
		<div v-if="items.length || error" class="moment-tools">
			<button type="button" class="moment-action" :disabled="loading || saving" @click="load()">Refresh</button>
			
		</div>
		<article v-for="item in visibleItems" :key="item.id" class="moment-card">
			<h2>{{ item.title }}</h2>
			<div v-if="item.author_photo && item.partner_photo" class="moment-photos">
				<figure><img :src="item.author_photo" :alt="name(item.author) + '’s answer'" loading="lazy" /><figcaption>{{ name(item.author) }}</figcaption></figure>
				<figure><img :src="item.partner_photo" :alt="name(item.partner) + '’s answer'" loading="lazy" /><figcaption>{{ name(item.partner) }}</figcaption></figure>
			</div>
			<p v-else class="moment-status">{{ canRespond(item) ? 'Both photos appear together once you’ve each answered.' : 'Your photo is in. Waiting for your partner.' }}</p>
			<label v-if="canRespond(item)" class="moment-action moment-upload">
				Add your photo
				<input type="file" accept="image/*" :disabled="saving" @change="submitPhoto(item.id, $event)" />
			</label>
		</article>
		<button v-if="hasMore" class="moment-action" type="button" :disabled="loading || saving" @click="load(true)">Show older</button>
	</section>
</template>

<script setup lang="ts">
const {
	userStore, items, visibleItems, composing, draft, error, loading, saving, hasMore, load, createMoment, name, canRespond, submitPhoto,
} = usePartnerMoments('photos')
</script>

<style scoped src="~/assets/css/partner-moments.css"></style>
