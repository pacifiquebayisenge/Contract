<template>
	<div class="card app-surface-card" :class="{ 'animate-item': !staticValue }">
		<div class="title font-color">{{ title }}</div>
		<div class="value font-color">
			<Vue3Countup v-if="value !== null && !staticValue" :number="value" :more-options="countupOptions" />
			<span v-else>{{ value === null ? '—' : formatter.format(value).replace(/,/g, ' ') }}</span>
		</div>
	</div>
</template>

<script setup lang="ts">
import { Vue3Countup } from 'vue3-countup'

defineProps<{
	title: string
	value: number | null
	staticValue?: boolean
}>()

const formatter = new Intl.NumberFormat('en-US')
const countupOptions = {
	useEasing: true,
	useGrouping: true,
	duration: 2,
	separator: ' ',
	decimal: '.',
}
</script>

<style scoped>
.card {
	padding: 16px;
	border-radius: 12px;
	background: white;
}
.title {
	font-size: 12px;
	font-weight: 600;
	color: #64748b;
	text-align: center;
	display: flex;
	justify-content: center;
}
.value {
	font-size: 24px;
	font-variant-numeric: tabular-nums;
	font-weight: 600;
	display: flex;
	justify-content: center;
}
</style>
