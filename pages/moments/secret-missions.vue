<script setup lang="ts">
const route = useRoute()
await navigateTo({ path: '/', query: { moment: 'mission', momentItem: route.query.item } }, { replace: true })
</script>

<template><div /></template>
