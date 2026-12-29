<script setup lang="ts">
import {
  AlertTriangle,
  CalendarDays,
  Command,
  Eye,
  EyeOff,
  HelpCircle,
  LayoutGrid,
  Moon,
  Plus,
  Search,
  Settings,
  Sun,
  Target,
  WifiOff,
  X,
} from 'lucide-vue-next'
import { useFocusStore } from '@/stores/useFocusStore'

defineEmits<{
  newTask: []
}>()

const store = useFocusStore()
</script>

<template>
  <header class="topbar">
    <div class="topbar-left">
      <div class="brand">
        <img src="/logo.png" alt="Focus" class="brand-logo" />
        <div class="brand-text">
          <span class="brand-name">Focus</span>
          <span class="offline-chip" title="所有数据仅保存在本机浏览器 IndexedDB，完全离线">
            <WifiOff :size="11" />
            纯离线
          </span>
        </div>
      </div>

      <nav class="view-tabs" aria-label="主视图切换">
        <button
          class="view-tab"
          :class="{ active: store.activeView.value === 'matrix' }"
          @click="store.activeView.value = 'matrix'"
        >
          <LayoutGrid :size="15" />
          <span>四象限</span>
        </button>
        <button
          class="view-tab"
          :class="{ active: store.activeView.value === 'schedule' }"
          @click="store.activeView.value = 'schedule'"
        >
          <CalendarDays :size="15" />
          <span>日程</span>
        </button>
        <button
          class="view-tab"
          :class="{ active: store.activeView.value === 'focus' }"
          @click="store.activeView.value = 'focus'"
        >
          <Target :size="15" />
          <span>专注模式</span>
        </button>
      </nav>
    </div>

    <div class="topbar-right">
      <div class="search-box">
        <Search :size="14" class="search-icon" />
        <input
          v-model="store.searchQuery.value"
          type="text"
          placeholder="筛选任务..."
          class="search-input"
        />
        <button
          v-if="store.searchQuery.value"
          class="search-clear"
          title="清除搜索"
          @click="store.searchQuery.value = ''"
        >
          <X :size="13" />
        </button>
      </div>

      <button
        v-if="store.stats.value.overdue > 0"
        class="pill-btn danger"
        title="查看逾期任务"
        @click="store.overdueModalOpen.value = true"
      >
        <AlertTriangle :size="14" />
        <span>{{ store.stats.value.overdue }} 项逾期</span>
      </button>

      <button
        class="pill-btn"
        :class="{ active: store.settings.value.showCompleted }"
        title="显示/隐藏已完成任务 (Ctrl+H)"
        @click="store.toggleShowCompleted()"
      >
        <Eye v-if="store.settings.value.showCompleted" :size="14" />
        <EyeOff v-else :size="14" />
        <span class="hide-sm">已完成</span>
      </button>

      <button
        class="pill-btn hide-md"
        title="打开命令面板 (Ctrl+K)"
        @click="store.commandPaletteOpen.value = true"
      >
        <Command :size="14" />
        <span>命令</span>
        <kbd>Ctrl K</kbd>
      </button>

      <button
        class="icon-btn"
        :title="store.settings.value.theme === 'dark' ? '切换浅色主题' : '切换深色主题'"
        @click="store.toggleTheme()"
      >
        <Sun v-if="store.settings.value.theme === 'dark'" :size="16" />
        <Moon v-else :size="16" />
      </button>

      <button
        class="icon-btn hide-sm"
        title="快捷键帮助 (Ctrl+/ 或 F1)"
        @click="store.shortcutsOpen.value = true"
      >
        <HelpCircle :size="16" />
      </button>

      <button
        class="icon-btn"
        title="设置与数据备份 (Ctrl+,)"
        @click="store.settingsOpen.value = true"
      >
        <Settings :size="16" />
      </button>

      <button class="pill-btn primary" title="新建任务 (Ctrl+N)" @click="$emit('newTask')">
        <Plus :size="15" />
        <span>新建</span>
      </button>
    </div>
  </header>
</template>

<style scoped>
.topbar {
  height: 60px;
  padding: 0 20px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 14px;
  background: var(--bg-elevated);
  backdrop-filter: blur(18px);
  border-bottom: 1px solid var(--border-subtle);
  flex-shrink: 0;
  z-index: 20;
}

.topbar-left,
.topbar-right {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}

.brand {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-right: 8px;
}

.brand-logo {
  width: 30px;
  height: 30px;
  border-radius: 8px;
  object-fit: cover;
}

.brand-text {
  display: flex;
  align-items: center;
  gap: 8px;
}

.brand-name {
  font-size: 16px;
  font-weight: 700;
  letter-spacing: -0.02em;
}

.offline-chip {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 7px;
  border-radius: 999px;
  font-size: 11px;
  font-weight: 500;
  color: var(--success);
  background: rgba(46, 213, 115, 0.12);
  border: 1px solid rgba(46, 213, 115, 0.25);
}

.view-tabs {
  display: inline-flex;
  align-items: center;
  padding: 3px;
  border-radius: 999px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
}

.view-tab {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 30px;
  padding: 0 13px;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 500;
  color: var(--text-secondary);
  white-space: nowrap;
  flex-shrink: 0;
  transition: all 0.15s ease;
}

.view-tab:hover {
  color: var(--text-primary);
}

.view-tab.active {
  background: var(--accent-soft);
  color: var(--accent);
  font-weight: 600;
}

.search-box {
  position: relative;
  display: flex;
  align-items: center;
  width: 190px;
}

.search-icon {
  position: absolute;
  left: 11px;
  color: var(--text-muted);
  pointer-events: none;
}

.search-input {
  width: 100%;
  height: 34px;
  padding: 0 28px 0 32px;
  border-radius: 999px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
  font-size: 13px;
  outline: none;
  transition: border-color 0.15s ease;
}

.search-input:focus {
  border-color: var(--accent-border);
}

.search-clear {
  position: absolute;
  right: 8px;
  color: var(--text-muted);
  display: inline-flex;
  padding: 2px;
}

.search-clear:hover {
  color: var(--text-primary);
}

@media (max-width: 1120px) {
  .hide-md {
    display: none;
  }
  .search-box {
    width: 150px;
  }
}

@media (max-width: 820px) {
  .topbar {
    padding: 0 12px;
    gap: 8px;
  }
  .offline-chip,
  .hide-sm,
  .search-box {
    display: none;
  }
}

@media (max-width: 640px) {
  .brand {
    margin-right: 0;
  }
  .brand-text {
    display: none;
  }
  .view-tab {
    padding: 0 10px;
    font-size: 12px;
    gap: 4px;
  }
  .topbar-right {
    gap: 6px;
  }
}
</style>
