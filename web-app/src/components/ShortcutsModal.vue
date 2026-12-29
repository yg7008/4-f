<script setup lang="ts">
import { X } from 'lucide-vue-next'
import { useFocusStore } from '@/stores/useFocusStore'

const store = useFocusStore()

const shortcuts = [
  { keys: 'Ctrl + K', desc: '打开全局命令面板' },
  { keys: 'Ctrl + N', desc: '新建任务' },
  { keys: 'Ctrl + F', desc: '切换专注模式' },
  { keys: 'Ctrl + H', desc: '显示 / 隐藏已完成任务' },
  { keys: 'Ctrl + ,', desc: '打开设置与数据备份' },
  { keys: 'Ctrl + / 或 F1', desc: '打开快捷键帮助' },
  { keys: '1 / 2 / 3 / 4', desc: '快速聚焦对应四象限（非输入状态）' },
  { keys: 'Esc', desc: '关闭弹窗或侧边任务抽屉' },
]
</script>

<template>
  <div
    v-if="store.shortcutsOpen.value"
    class="modal-backdrop"
    @click="store.shortcutsOpen.value = false"
  >
    <div class="modal-card shortcuts-card" role="dialog" aria-modal="true" aria-label="键盘快捷键" @click.stop>
      <header class="modal-head">
        <h3>键盘快捷键</h3>
        <button class="icon-btn" aria-label="关闭快捷键帮助" @click="store.shortcutsOpen.value = false">
          <X :size="16" />
        </button>
      </header>

      <div class="shortcuts-body">
        <div v-for="item in shortcuts" :key="item.keys" class="shortcut-row">
          <span>{{ item.desc }}</span>
          <kbd>{{ item.keys }}</kbd>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.shortcuts-card {
  max-width: 440px;
}

.modal-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 15px 18px;
  border-bottom: 1px solid var(--border-subtle);
}

.modal-head h3 {
  margin: 0;
  font-size: 16px;
}

.shortcuts-body {
  padding: 14px 18px 18px;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.shortcut-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 9px 12px;
  border-radius: 10px;
  background: var(--bg-pill);
  font-size: 13px;
}
</style>
