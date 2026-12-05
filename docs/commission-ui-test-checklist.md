# Commission UI test checklist

- Open الإدارة > نسب دوجري.
- Confirm default rate is 0%.
- Change default to 5% and save; reload to confirm persistence.
- Assign a provider-specific 10% rate and verify it overrides the default.
- Restore the provider to the default rate.
- Confirm rates apply only to orders created after the change.
- Confirm the finance ledger appears only after both payment confirmations.
