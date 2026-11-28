<script setup lang="ts">
const route = useRoute()
await navigateTo({ path: '/', query: { moment: 'joke', momentItem: route.query.item } }, { replace: true })
</script>

<template><div /></template>
