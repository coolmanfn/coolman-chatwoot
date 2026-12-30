<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { stripInlineBase64Images } from 'dashboard/helper/editorHelper';
import WootMessageEditor from 'dashboard/components/widgets/WootWriter/Editor.vue';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { INBOX_TYPES } from 'dashboard/helper/inbox';
import NextInput from 'dashboard/components-next/input/Input.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  messageSignature: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['updateSignature']);

const { t } = useI18n();
const store = useStore();
const inboxes = useMapGetter('inboxes/getInboxes');
const accountId = useMapGetter('getCurrentAccountId');
const user = useMapGetter('getCurrentUser');
const inboxId = ref(null);
const signature = ref('');
const friendlyName = ref('');
const inbox = computed(() =>
  inboxes.value.find(item => item.id === inboxId.value)
);
const supportsFriendlyName = computed(() =>
  [INBOX_TYPES.EMAIL, INBOX_TYPES.WEB].includes(inbox.value?.channel_type)
);

onMounted(() => {
  if (!inboxes.value.length) store.dispatch('inboxes/get');
});
watch(accountId, () => {
  inboxId.value = null;
});
watch(
  [inboxId, () => props.messageSignature],
  () => {
    const identity = user.value.inbox_identities?.[inboxId.value];
    signature.value = inboxId.value
      ? identity?.signature || ''
      : props.messageSignature || '';
    friendlyName.value = identity?.friendly_name || '';
  },
  { immediate: true }
);

const updateSignature = () => {
  const { sanitizedContent, hasInlineImages } = stripInlineBase64Images(
    signature.value || ''
  );
  signature.value = sanitizedContent.trim();
  if (hasInlineImages) {
    useAlert(
      t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE_SECTION.INLINE_IMAGE_WARNING')
    );
  }
  if (inboxId.value) {
    emit('updateSignature', signature.value, {
      inbox_id: inboxId.value,
      account_id: Number(accountId.value),
      signature: signature.value,
      friendly_name: friendlyName.value.trim(),
    });
  } else {
    emit('updateSignature', signature.value);
  }
};
</script>

<template>
  <form class="flex flex-col gap-6" @submit.prevent="updateSignature()">
    <label class="grid gap-2 text-sm font-medium text-n-slate-12">
      {{ t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.INBOX') }}
      <select
        v-model="inboxId"
        class="rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2"
      >
        <option :value="null">
          {{ t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.DEFAULT') }}
        </option>
        <option v-for="item in inboxes" :key="item.id" :value="item.id">
          {{ item.name }}
        </option>
      </select>
    </label>
    <NextInput
      v-if="supportsFriendlyName"
      v-model="friendlyName"
      :label="t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.FRIENDLY_NAME')"
      :placeholder="user.available_name"
      :message="t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.FRIENDLY_HINT')"
    />
    <p v-if="inboxId" class="text-sm text-n-slate-11">
      {{ t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.INHERIT') }}
    </p>
    <WootMessageEditor
      id="message-signature-input"
      :key="inboxId ?? 'default'"
      v-model="signature"
      class="message-editor h-[10rem] !px-3"
      is-format-mode
      :placeholder="$t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE.PLACEHOLDER')"
      channel-type="Context::MessageSignature"
      :enable-suggestions="false"
    />
    <div>
      <NextButton
        type="submit"
        :label="$t('PROFILE_SETTINGS.FORM.MESSAGE_SIGNATURE_SECTION.BTN_TEXT')"
      />
    </div>
  </form>
</template>
