class V2::Reports::ParticipationBuilder
  pattr_initialize [:account!, :dimension!, :range!]

  def build
    messages = message_totals
    calls = answered_call_totals
    rows = entities.order(:name, :id).pluck(:id, :name).map do |id, name|
      outgoing, conversations = messages.fetch(id, [0, 0])
      row = { id: id, name: name, outgoing_messages_count: outgoing, unique_conversations_count: conversations }
      row[:answered_calls_count] = calls.fetch(id, 0) if calls
      row
    end
    V2::Reports::ZadarmaBuilder.new(account: account, dimension: dimension, range: range).append_to(rows)
  end

  private

  def entities
    dimension == 'agent' ? account.users : account.inboxes
  end

  def message_totals
    scope = account.messages.outgoing.reorder(nil).where(created_at: range, private: false)
                   .where.not(content_type: :voice_call).where.not(status: :failed)
    scope = scope.where(sender_type: 'User') if dimension == 'agent'
    column = dimension == 'agent' ? :sender_id : :inbox_id
    messages = Message.arel_table

    scope.group(column).pluck(column, messages[:id].count, messages[:conversation_id].count(true)).to_h do |id, total, unique|
      [id, [total, unique]]
    end
  end

  def answered_call_totals
    nil
  end
end

V2::Reports::ParticipationBuilder.prepend_mod_with('V2::Reports::ParticipationBuilder')
