<script setup>
import { computed } from 'vue';
import MessageFormatter from 'shared/helpers/MessageFormatter';
import {
  cleanSignature,
  stripUnsupportedMarkdown,
} from 'dashboard/helper/editorHelper';

const props = defineProps({
  signature: { type: String, required: true },
  body: { type: String, required: true },
  channelType: { type: String, required: true },
});

const prepared = computed(() =>
  cleanSignature(stripUnsupportedMarkdown(props.signature, props.channelType))
);
const preview = computed(
  () => new MessageFormatter(prepared.value).formattedMessage
);
const isPresent = computed(() =>
  Boolean(prepared.value && props.body.trimEnd().endsWith(prepared.value))
);
</script>

<template>
  <details v-show="isPresent" class="py-2 text-sm text-n-slate-11">
    <summary class="cursor-pointer">
      {{ $t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.PREVIEW') }}
    </summary>
    <div
      v-dompurify-html="preview"
      class="prose prose-bubble mt-2 max-h-32 overflow-auto rounded-lg bg-n-alpha-2 p-2"
    />
  </details>
</template>
