<script setup lang="ts">
const route = useRoute()
const paths: Record<string, string> = {"letter":"open-later","joke":"inside-jokes","mission":"secret-missions","photos":"two-perspectives"}
const kind = typeof route.query.kind === 'string' ? route.query.kind : 'letter'
await navigateTo('/moments/' + (paths[kind] ?? paths.letter), { replace: true })
</script>

<template><div /></template>
