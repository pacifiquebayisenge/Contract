<script setup lang="ts">
const route = useRoute()
const kind = typeof route.query.kind === 'string' ? route.query.kind : 'letter'
await navigateTo({ path: '/', query: { moment: kind, momentItem: route.query.item } }, { replace: true })
</script>

<template><div /></template>
