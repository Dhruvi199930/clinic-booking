class AddNoOverlapConstraintToAppointments < ActiveRecord::Migration[8.0]
  # The database refuses two appointments for the same practitioner whose times
  # overlap, even if two requests pass the model validation at the same moment.
  # btree_gist lets one GiST index combine "practitioner_id =" with the range
  # check. tsrange's default bounds are [start, end), so back-to-back bookings
  # (10:00-10:30 and 10:30-11:00) don't count as overlapping.
  def change
    enable_extension "btree_gist"

    add_exclusion_constraint :appointments,
      "practitioner_id WITH =, tsrange(starts_at, ends_at) WITH &&",
      using: :gist, name: "appointments_no_overlap"
  end
end
