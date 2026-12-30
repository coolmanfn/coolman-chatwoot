class Zadarma::ExtensionAssignment
  class Conflict < StandardError; end

  def initialize(account, pbx_id = ZadarmaExtension::DEFAULT_PBX)
    @account = account
    raise Conflict unless pbx_id.is_a?(String) && pbx_id.match?(ZadarmaExtension::PBX_FORMAT)

    @lines = account.zadarma_extensions.where(pbx_id: pbx_id)
  end

  # Agent settings take effect now. A stale edit must never clear somebody else's line.
  def replace!(member, number, previous: :unspecified)
    number = normalize(number)
    @account.with_lock do
      old = current_line(member, previous)
      next if old&.extension == number

      raise Conflict if number && @lines.active.exists?(extension: number)

      change!(old, member, number)
    end
  rescue ActiveRecord::RecordNotUnique
    raise Conflict
  end

  # Only the reports screen can resolve previously unknown historical calls.
  def map_observed!(number, member)
    @account.with_lock do
      old = @lines.active.find_by(extension: number)
      next if old&.account_user_id == member&.id

      first_mapping = !@lines.exists?(extension: number)
      change!(old, member, number, include_past: first_mapping)
    end
  end

  private

  def normalize(number)
    raise Conflict unless number.nil? || number.is_a?(String)

    number&.strip.presence
  end

  def current_line(member, previous)
    lines = @lines.active.where(account_user: member)
    if previous == :unspecified
      raise Conflict if lines.limit(2).size > 1

      return lines.first
    end

    return nil if previous.nil? && !lines.exists?

    raise Conflict unless previous.is_a?(String)

    lines.find_by(extension: previous) || raise(Conflict)
  end

  def change!(old, member, number, include_past: false)
    now = Time.current
    old&.update!(ends_at: now)
    return unless member && number

    @lines.create!(account_user: member, extension: number, starts_at: include_past ? nil : now)
  end
end
