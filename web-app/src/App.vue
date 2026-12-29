<script setup lang="ts">
import { onMounted, onUnmounted, ref } from 'vue'
import type { QuadrantKey } from '@/types/focus'
import { QUADRANTS } from '@/types/focus'
import { initFocusStore, useFocusStore } from '@/stores/useFocusStore'
import TopBar from '@/components/TopBar.vue'
import MobileTabBar from '@/components/MobileTabBar.vue'
import MatrixView from '@/components/MatrixView.vue'
import ScheduleView from '@/components/ScheduleView.vue'
import FocusModeView from '@/components/FocusModeView.vue'
import TaskDrawer from '@/components/TaskDrawer.vue'
import NewTaskModal from '@/components/NewTaskModal.vue'
import CommandPalette from '@/components/CommandPalette.vue'
import SettingsModal from '@/components/SettingsModal.vue'
import OverdueModal from '@/components/OverdueModal.vue'
import ShortcutsModal from '@/components/ShortcutsModal.vue'

const store = useFocusStore()
const newTaskOpen = ref(false)
const newTaskQuadrant = ref<QuadrantKey | null>(null)

function openNewTask(quadrant: QuadrantKey | null = null): void {
  newTaskQuadrant.value = quadrant
  newTaskOpen.value = true
}

function isEditableElement(target: EventTarget | null): boolean {
  if (!(target instanceof HTMLElement)) return false
  const tag = target.tagName
  return tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || target.isContentEditable
}

function handleKeydown(e: KeyboardEvent): void {
  const mod = e.ctrlKey || e.metaKey
  const key = e.key.toLowerCase()

  if (mod && key === 'k') {
    e.preventDefault()
    store.commandPaletteOpen.value = !store.commandPaletteOpen.value
    return
  }

  if (mod && key === 'n') {
    e.preventDefault()
    openNewTask(null)
    return
  }

  if (mod && key === 'f') {
    e.preventDefault()
    store.activeView.value = store.activeView.value === 'focus' ? 'matrix' : 'focus'
    return
  }

  if (mod && key === 'h') {
    e.preventDefault()
    store.toggleShowCompleted()
    return
  }

  if (mod && e.key === ',') {
    e.preventDefault()
    store.settingsOpen.value = !store.settingsOpen.value
    return
  }

  if ((mod && e.key === '/') || e.key === 'F1') {
    e.preventDefault()
    store.shortcutsOpen.value = !store.shortcutsOpen.value
    return
  }

  if (e.key === 'Escape') {
    if (store.commandPaletteOpen.value) store.commandPaletteOpen.value = false
    else if (newTaskOpen.value) newTaskOpen.value = false
    else if (store.settingsOpen.value) store.settingsOpen.value = false
    else if (store.shortcutsOpen.value) store.shortcutsOpen.value = false
    else if (store.overdueModalOpen.value) store.overdueModalOpen.value = false
    else if (store.selectedTaskId.value) store.selectedTaskId.value = null
    else if (store.mobileMatrixQuadrant.value) store.mobileMatrixQuadrant.value = null
    return
  }

  if (!mod && !e.altKey && !isEditableElement(e.target)) {
    if (e.key >= '1' && e.key <= '4') {
      const idx = Number(e.key) - 1
      const targetQuadrant = QUADRANTS[idx]
      if (targetQuadrant) {
        store.focusQuadrant.value = targetQuadrant.key
        store.activeView.value = 'focus'
      }
    }
  }
}

onMounted(async () => {
  await initFocusStore()
  window.addEventListener('keydown', handleKeydown)
})

onUnmounted(() => {
  window.removeEventListener('keydown', handleKeydown)
})
</script>

<template>
  <div class="app-shell">
    <TopBar @new-task="openNewTask(null)" />

    <main class="app-main">
      <div v-if="!store.isReady.value" class="loading-state">
        正在加载本地离线数据...
      </div>
      <template v-else>
        <MatrixView v-if="store.activeView.value === 'matrix'" />
        <ScheduleView
          v-else-if="store.activeView.value === 'schedule'"
          @new-task="openNewTask(null)"
        />
        <FocusModeView v-else />
      </template>

      <TaskDrawer />
    </main>

    <MobileTabBar />

    <NewTaskModal
      :open="newTaskOpen"
      :default-quadrant="newTaskQuadrant"
      @close="newTaskOpen = false"
    />
    <CommandPalette @new-task="openNewTask(null)" />
    <SettingsModal />
    <OverdueModal />
    <ShortcutsModal />

    <Transition name="toast">
      <div v-if="store.toastMessage.value" class="toast">
        {{ store.toastMessage.value }}
      </div>
    </Transition>
  </div>
</template>

<style scoped>
.app-shell {
  height: 100%;
  display: flex;
  flex-direction: column;
  overflow: hidden;
}

.app-main {
  flex: 1;
  min-height: 0;
  display: flex;
  overflow: hidden;
}

.loading-state {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--text-secondary);
  font-size: 14px;
}

.toast {
  position: fixed;
  bottom: 22px;
  left: 50%;
  transform: translateX(-50%);
  padding: 9px 16px;
  border-radius: 999px;
  background: var(--bg-elevated);
  border: 1px solid var(--accent-border);
  box-shadow: var(--shadow-md);
  font-size: 13px;
  font-weight: 500;
  color: var(--text-primary);
  z-index: 200;
}

.toast-enter-active,
.toast-leave-active {
  transition: all 0.2s ease;
}

.toast-enter-from,
.toast-leave-to {
  opacity: 0;
  transform: translate(-50%, 10px);
}
</style>
