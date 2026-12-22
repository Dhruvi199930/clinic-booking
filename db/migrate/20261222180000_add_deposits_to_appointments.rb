class AddDepositsToAppointments < ActiveRecord::Migration[8.0]
  OVERLAP = "practitioner_id WITH =, tsrange(starts_at, ends_at) WITH &&".freeze

  def change
    # Existing and staff-made bookings need no deposit, so they start confirmed.
    add_column :appointments, :status, :string, null: false, default: "confirmed"
    add_column :appointments, :hold_expires_at, :datetime
    add_column :appointments, :paid_at, :datetime
    add_column :appointments, :stripe_checkout_session_id, :string
    add_column :appointments, :stripe_checkout_url, :text
    add_column :appointments, :stripe_payment_intent_id, :string
    add_index :appointments, :stripe_checkout_session_id, unique: true
    add_index :appointments, :hold_expires_at, where: "status = 'pending_payment'"

    # An expired hold must stop blocking its slot, but the row stays so a late
    # payment can still find it (and be refunded if the slot is gone).
    remove_exclusion_constraint :appointments, OVERLAP, using: :gist, name: "appointments_no_overlap"
    add_exclusion_constraint :appointments, OVERLAP, using: :gist, where: "status <> 'expired'", name: "appointments_no_overlap"

    create_table :stripe_events do |t|
      t.string :stripe_id, null: false, index: { unique: true }
      t.string :event_type, null: false
      t.timestamps
    end
  end
end
