<script setup lang="ts">
import { CalendarDays, LayoutGrid, Target } from 'lucide-vue-next'
import { useFocusStore } from '@/stores/useFocusStore'

const store = useFocusStore()

function goMatrix(): void {
  store.activeView.value = 'matrix'
  store.mobileMatrixQuadrant.value = null
}
</script>

<template>
  <nav class="mobile-tabbar" aria-label="移动端主导航">
    <button
      type="button"
      class="tab-item"
      :class="{ active: store.activeView.value === 'matrix' }"
      @click="goMatrix"
    >
      <LayoutGrid :size="20" :stroke-width="store.activeView.value === 'matrix' ? 2.2 : 1.8" />
      <span>四象限</span>
    </button>

    <button
      type="button"
      class="tab-item"
      :class="{ active: store.activeView.value === 'schedule' }"
      @click="store.activeView.value = 'schedule'"
    >
      <CalendarDays :size="20" :stroke-width="store.activeView.value === 'schedule' ? 2.2 : 1.8" />
      <span>日程</span>
    </button>

    <button
      type="button"
      class="tab-item"
      :class="{ active: store.activeView.value === 'focus' }"
      @click="store.activeView.value = 'focus'"
    >
      <Target :size="20" :stroke-width="store.activeView.value === 'focus' ? 2.2 : 1.8" />
      <span>专注</span>
    </button>
  </nav>
</template>

<style scoped>
.mobile-tabbar {
  display: none;
}

@media (max-width: 680px) {
  .mobile-tabbar {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    height: calc(56px + env(safe-area-inset-bottom, 0px));
    padding-bottom: env(safe-area-inset-bottom, 0px);
    background: var(--bg-elevated);
    backdrop-filter: blur(18px);
    border-top: 1px solid var(--border-subtle);
    flex-shrink: 0;
    z-index: 25;
  }

  .tab-item {
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 3px;
    font-size: 11px;
    font-weight: 500;
    color: var(--text-muted);
    transition: color 0.15s ease;
  }

  .tab-item.active {
    color: var(--accent);
    font-weight: 600;
  }
}
</style>
