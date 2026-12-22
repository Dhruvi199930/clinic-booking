class User < ApplicationRecord
  ROLES = %w[staff patient].freeze

  has_secure_password
  belongs_to :patient, optional: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :role, inclusion: { in: ROLES }
  validates :patient, presence: true, if: :patient_account?
  validates :time_zone, inclusion: { in: ->(_) { ActiveSupport::TimeZone.all.map(&:name) } }
  validate :email_not_already_a_clinic_patient, on: :create, if: :patient_account?

  def staff?
    role == "staff"
  end

  def patient_account?
    role == "patient"
  end

  private

  # Someone the clinic already has on file can't claim that record by signing
  # up with the same email; the front desk links those accounts.
  def email_not_already_a_clinic_patient
    return if patient&.persisted?

    if Patient.exists?(email: email)
      errors.add(:email, "is already on file at the clinic. Ask the front desk to set up your account.")
    end
  end
end
