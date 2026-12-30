<script setup>
import { computed, onMounted } from 'vue';
import { useMapGetter, useStore } from 'dashboard/composables/store';

const sharing = defineModel({ type: Object, required: true });
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');
const recipients = computed(() =>
  agents.value.filter(agent => agent.id !== currentUserId.value)
);

const all = computed({
  get: () => sharing.value.shared_with_all,
  set: value => {
    sharing.value = { shared_with_all: value, shared_agent_ids: [] };
  },
});

const selected = computed({
  get: () => sharing.value.shared_agent_ids,
  set: ids => {
    sharing.value = { shared_with_all: false, shared_agent_ids: ids };
  },
});

onMounted(() => {
  if (!agents.value.length) store.dispatch('agents/get');
});
</script>

<template>
  <fieldset class="grid gap-2 text-sm text-n-slate-12">
    <legend class="mb-2 font-medium">{{ $t('FILTER.SHARING.TITLE') }}</legend>
    <label class="flex items-center gap-2">
      <input v-model="all" type="checkbox" />
      {{ $t('FILTER.SHARING.ALL') }}
    </label>
    <div v-if="!all" class="grid gap-2">
      <span class="text-n-slate-11">{{ $t('FILTER.SHARING.SELECT') }}</span>
      <div class="grid gap-2 max-h-32 overflow-y-auto">
        <label
          v-for="agent in recipients"
          :key="agent.id"
          class="flex items-center gap-2"
        >
          <input v-model="selected" type="checkbox" :value="agent.id" />
          {{ agent.name }}
        </label>
      </div>
    </div>
  </fieldset>
</template>
