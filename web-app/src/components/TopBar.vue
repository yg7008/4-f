<script setup lang="ts">
import {
  AlertTriangle,
  CalendarDays,
  Command,
  LayoutGrid,
  Moon,
  Plus,
  Search,
  Settings,
  Sun,
  Target,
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
          <span class="mobile-meta">
            {{ store.stats.value.active }} 待办
          </span>
        </div>
      </div>

      <nav class="view-tabs" aria-label="主视图切换">
        <button
          class="view-tab"
          :class="{ active: store.activeView.value === 'matrix' }"
          @click="
            store.activeView.value = 'matrix';
            store.mobileMatrixQuadrant.value = null
          "
        >
          <LayoutGrid :size="14" />
          <span>四象限</span>
        </button>
        <button
          class="view-tab"
          :class="{ active: store.activeView.value === 'schedule' }"
          @click="store.activeView.value = 'schedule'"
        >
          <CalendarDays :size="14" />
          <span>日程</span>
        </button>
        <button
          class="view-tab"
          :class="{ active: store.activeView.value === 'focus' }"
          @click="store.activeView.value = 'focus'"
        >
          <Target :size="14" />
          <span>专注</span>
        </button>
      </nav>
    </div>

    <div class="topbar-right">
      <div class="search-box">
        <Search :size="14" class="search-icon" />
        <input
          v-model="store.searchQuery.value"
          type="text"
          placeholder="搜索任务..."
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
        class="pill-btn danger overdue-btn"
        title="查看逾期任务"
        @click="store.overdueModalOpen.value = true"
      >
        <AlertTriangle :size="14" />
        <span class="overdue-full">{{ store.stats.value.overdue }} 逾期</span>
        <span class="overdue-short">{{ store.stats.value.overdue }}</span>
      </button>

      <button
        class="pill-btn cmd-btn"
        title="打开命令面板 (Ctrl+K)"
        @click="store.commandPaletteOpen.value = true"
      >
        <Command :size="13" />
        <kbd>Ctrl K</kbd>
      </button>

      <button
        class="icon-btn desktop-only"
        :title="store.settings.value.theme === 'dark' ? '切换浅色主题' : '切换深色主题'"
        @click="store.toggleTheme()"
      >
        <Sun v-if="store.settings.value.theme === 'dark'" :size="15" />
        <Moon v-else :size="15" />
      </button>

      <button
        class="icon-btn"
        title="设置与数据备份 (Ctrl+,)"
        @click="store.settingsOpen.value = true"
      >
        <Settings :size="15" />
      </button>

      <button class="pill-btn primary new-btn" title="新建任务 (Ctrl+N)" @click="$emit('newTask')">
        <Plus :size="15" />
        <span>新建</span>
      </button>
    </div>
  </header>
</template>

<style scoped>
.topbar {
  height: 54px;
  padding: 0 18px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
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
  gap: 8px;
  min-width: 0;
}

.brand {
  display: flex;
  align-items: center;
  gap: 9px;
  margin-right: 10px;
}

.brand-logo {
  width: 26px;
  height: 26px;
  border-radius: 7px;
  object-fit: cover;
}

.brand-text {
  display: flex;
  align-items: baseline;
  gap: 8px;
}

.brand-name {
  font-size: 15px;
  font-weight: 700;
  letter-spacing: -0.02em;
}

.mobile-meta {
  display: none;
}

.view-tabs {
  display: inline-flex;
  align-items: center;
  padding: 3px;
  border-radius: 10px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
}

.view-tab {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 28px;
  padding: 0 12px;
  border-radius: 7px;
  font-size: 13px;
  font-weight: 500;
  color: var(--text-secondary);
  white-space: nowrap;
  flex-shrink: 0;
  transition: all 0.14s ease;
}

.view-tab:hover {
  color: var(--text-primary);
}

.view-tab.active {
  background: var(--bg-card-hover);
  color: var(--text-primary);
  font-weight: 600;
  box-shadow: 0 1px 2px rgba(0, 0, 0, 0.18);
}

.search-box {
  position: relative;
  display: flex;
  align-items: center;
  width: 180px;
}

.search-icon {
  position: absolute;
  left: 10px;
  color: var(--text-muted);
  pointer-events: none;
}

.search-input {
  width: 100%;
  height: 32px;
  padding: 0 26px 0 30px;
  border-radius: 9px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
  font-size: 12.5px;
  outline: none;
  transition: border-color 0.15s ease;
}

.search-input:focus {
  border-color: var(--accent-border);
}

.search-clear {
  position: absolute;
  right: 7px;
  color: var(--text-muted);
  display: inline-flex;
  padding: 2px;
}

.cmd-btn {
  height: 32px;
  padding: 0 9px;
  border-radius: 9px;
}

.new-btn {
  height: 32px;
  padding: 0 12px;
  border-radius: 9px;
  font-size: 13px;
}

.overdue-short {
  display: none;
}

@media (max-width: 1024px) {
  .cmd-btn {
    display: none;
  }
  .search-box {
    width: 148px;
  }
}

@media (max-width: 820px) {
  .search-box {
    display: none;
  }
}

@media (max-width: 680px) {
  .topbar {
    height: 52px;
    padding: 0 14px;
  }

  .view-tabs,
  .desktop-only {
    display: none;
  }

  .brand {
    margin-right: 0;
  }

  .mobile-meta {
    display: inline;
    font-size: 12px;
    font-weight: 500;
    color: var(--text-muted);
  }

  .overdue-full {
    display: none;
  }

  .overdue-short {
    display: inline;
  }

  .overdue-btn {
    height: 32px;
    padding: 0 9px;
    border-radius: 9px;
  }
}
</style>
