<script setup lang="ts">
import type { User } from './user'

defineProps<{ user: User }>()
</script>

<template>
  <p>{{ user.name }}</p>
</template>
