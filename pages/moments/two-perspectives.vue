<script setup lang="ts">
const route = useRoute()
await navigateTo({ path: '/', query: { moment: 'photos', momentItem: route.query.item } }, { replace: true })
</script>

<template><div /></template>
