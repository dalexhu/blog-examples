<script setup lang="ts">
import BaseButton from '@/shared/BaseButton.vue'
import { UserCard, type User } from '@/features/users'

const buyer: User = { id: 1, name: 'Ann' }
</script>

<template>
  <section>
    <UserCard :user="buyer" />
    <BaseButton label="Pay" />
  </section>
</template>
