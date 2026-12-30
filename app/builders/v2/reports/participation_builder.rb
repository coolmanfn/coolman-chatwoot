class V2::Reports::ParticipationBuilder
  pattr_initialize [:account!, :dimension!, :range!]

  def build
    messages = message_totals
    calls = answered_calls&.group(call_column)&.count
    rows = entities.order(:name, :id).pluck(:id, :name).map do |id, name|
      outgoing, conversations = messages.fetch(id, [0, 0])
      row = { id: id, name: name, outgoing_messages_count: outgoing, unique_conversations_count: conversations }
      row[:answered_calls_count] = calls.fetch(id, 0) if calls
      row
    end
    zadarma.append_to(rows)
  end

  def trend(interval:, zone:, entity_id:)
    ids = entity_id ? entities.find(entity_id).id : entities.reorder(nil).select(:id)
    messages = message_scope.where(message_column => ids)
    calls = answered_calls&.where(call_column => ids)
    series = V2::Reports::ParticipationTrend.new(range: range, interval: interval, zone: zone)
    series.build(messages, calls, zadarma.trend_calls(entity_id))
  end

  private

  def zadarma
    V2::Reports::ZadarmaBuilder.new(account: account, dimension: dimension, range: range)
  end

  def entities
    dimension == 'agent' ? account.users : account.inboxes
  end

  def message_column
    dimension == 'agent' ? :sender_id : :inbox_id
  end

  def call_column
    dimension == 'agent' ? :accepted_by_agent_id : :inbox_id
  end

  def message_scope
    scope = account.messages.outgoing.reorder(nil).where(created_at: range, private: false)
                   .where.not(content_type: :voice_call).where.not(status: :failed)
    dimension == 'agent' ? scope.where(sender_type: 'User') : scope
  end

  def message_totals
    column = message_column
    messages = Message.arel_table

    message_scope.group(column).pluck(column, messages[:id].count, messages[:conversation_id].count(true)).to_h do |id, total, unique|
      [id, [total, unique]]
    end
  end

  def answered_calls
    nil
  end
end

V2::Reports::ParticipationBuilder.prepend_mod_with('V2::Reports::ParticipationBuilder')
