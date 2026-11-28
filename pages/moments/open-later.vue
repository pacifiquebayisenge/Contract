<script setup lang="ts">
const route = useRoute()
await navigateTo({ path: '/', query: { moment: 'letter', momentItem: route.query.item } }, { replace: true })
</script>

<template><div /></template>
