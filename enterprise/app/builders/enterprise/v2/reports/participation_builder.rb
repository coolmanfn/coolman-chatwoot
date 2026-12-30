module Enterprise::V2::Reports::ParticipationBuilder
  private

  def answered_call_totals
    column = dimension == 'agent' ? :accepted_by_agent_id : :inbox_id
    account.calls.incoming.where(created_at: range, status: %w[in_progress completed failed])
           .where.not(accepted_by_agent_id: nil).where(answer_confirmed).group(column).count
  end

  # A Twilio reservation can be released without the agent joining. Match Call#answered_by_agent?.
  def answer_confirmed
    calls = Call.arel_table
    broadcast = Arel::Nodes::InfixOperation.new('->>', calls[:meta], Arel::Nodes.build_quoted('accepted_broadcast_at'))
    calls[:provider].eq(Call.providers.fetch('whatsapp')).or(calls[:started_at].not_eq(nil)).or(broadcast.not_eq(nil))
  end
end
