<script setup lang="ts">
import { QUADRANTS } from '@/types/focus'
import QuadrantCard from '@/components/QuadrantCard.vue'
</script>

<template>
  <div class="matrix-grid">
    <QuadrantCard v-for="meta in QUADRANTS" :key="meta.key" :meta="meta" />
  </div>
</template>

<style scoped>
.matrix-grid {
  flex: 1;
  min-height: 0;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  grid-template-rows: repeat(2, minmax(0, 1fr));
  gap: 14px;
  padding: 16px;
}

@media (max-width: 900px) {
  .matrix-grid {
    grid-template-columns: 1fr;
    grid-template-rows: auto;
    overflow-y: auto;
  }
}
</style>
