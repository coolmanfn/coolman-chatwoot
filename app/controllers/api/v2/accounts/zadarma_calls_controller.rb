class Api::V2::Accounts::ZadarmaCallsController < Api::V1::Accounts::BaseController
  before_action :verify_bridge
  wrap_parameters false

  def mappings
    return head :unprocessable_entity unless valid_lookup?

    response.headers['Cache-Control'] = 'no-store'
    render json: { pbx_id: pbx_id, mappings: lookup_lines.joins(:account_user).pluck(:extension, AccountUser.arel_table[:user_id]).to_h }
  end

  def create
    return head :unprocessable_entity unless valid_payload?

    save_call
    head :no_content
  rescue ActiveRecord::RecordNotUnique
    head :conflict
  end

  private

  def pbx_id
    request.headers.fetch('X-Zadarma-PBX', ZadarmaExtension::DEFAULT_PBX)
  end

  def lookup_lines
    lines = Current.account.zadarma_extensions.where(pbx_id: pbx_id)
    lines = lines.where(extension: params[:extension]) if params.key?(:extension)
    params.key?(:at) ? lines.at(Time.zone.at(params[:at].to_i)) : lines.active
  end

  def valid_lookup?
    return false if params.key?(:at) && !/\A[1-9][0-9]{0,9}\z/.match?(params[:at].to_s)

    !params.key?(:extension) || ZadarmaExtension::NUMBER_FORMAT.match?(params[:extension].to_s)
  end

  def verify_bridge
    return head :forbidden unless pbx_id.match?(ZadarmaExtension::PBX_FORMAT)

    secret = ENV[ZadarmaExtension.token_key(Current.account.id, pbx_id)].to_s
    supplied = request.headers['X-Zadarma-Token'].to_s
    return if authenticate_by_access_token? && secret.bytesize >= 32 && ActiveSupport::SecurityUtils.secure_compare(secret, supplied)

    head :forbidden
  end

  def payload
    @payload ||= ActionController::Parameters.new(request.request_parameters)
  end

  def valid_payload?
    required = %w[pbx_call_id direction disposition extension]
    allowed = required + %w[revision started_at voicemail inbox_id agent_id callback_of]
    payload.keys.all? { |key| allowed.include?(key) } && required.all? { |key| payload[key].is_a?(String) } &&
      valid_metadata? && valid_numbers?
  end

  def valid_metadata?
    [true, false].include?(payload['voicemail']) && (payload['callback_of'].nil? || payload['callback_of'].is_a?(String))
  end

  def valid_numbers?
    %w[inbox_id agent_id].all? { |key| payload[key].nil? || positive_id?(payload[key]) } &&
      positive_id?(payload['revision']) && payload['started_at'].is_a?(Integer) && payload['started_at'].between?(1, 9_999_999_999)
  end

  def positive_id?(value)
    value.is_a?(Integer) && value.between?(1, 9_223_372_036_854_775_807)
  end

  def save_call
    ZadarmaCall.transaction do
      call = Current.account.zadarma_calls.lock.find_or_initialize_by(pbx_id: pbx_id, pbx_call_id: payload['pbx_call_id'])
      next if call.persisted? && call.revision >= payload['revision']

      attributes = payload.permit(:direction, :disposition, :extension, :revision, :inbox_id, :agent_id, :voicemail, :callback_of)
      attributes[:agent_id] = call.agent_id if call.agent_id && call.extension == attributes[:extension]
      call.update!(attributes.merge(started_at: Time.zone.at(payload['started_at'])))
    end
  end
end
