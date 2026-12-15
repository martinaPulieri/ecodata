# Guided Cleaning review

Open Cleaning from a completed Results run. Supported corrections are grouped by cleaning type, source table and field. Each group shows the original value, proposed value, selected corrections and findings that will remain unchanged. The preview shows up to ten corrections per page, with pagination below the table.

Select the corrections to include and choose Confirm & next. Keep this group unchanged explicitly excludes its corrections. Choices are preserved when browsing groups; changing a selection requires confirmation again. Confirm every group before applying. Excluded or ambiguous findings are never corrected automatically.

Apply confirmed corrections & validate publishes all selected groups together as one new dataset version and revalidates it. The original source remains preserved. Confirmed groups stay visible and read-only during execution and afterwards, with progress below. Changing the source, configuration or Results run starts a new review. A failed cleaning operation before publication unlocks the review for correction and retry.

Below the review and progress, Add new dataset returns to Configuration, Download report offers PDF, HTML and Word reports, and Next continues to Dataset selection once revalidation completes, including completion with limitations. Review Results for remaining findings. A version with no supported corrections, or a review explicitly keeping all groups unchanged, can proceed without creating another version. Failed or cancelled revalidation does not enable Next.

After cleaning, the report uses the saved cleaned version while the retained review still displays its original source. Download cleaned dataset appears only after revalidation completes, including completion with limitations. It remains hidden while revalidation is pending, running, failed or cancelled. Switching to another saved cleaned version also requires its latest validation for the selected configuration to be complete before showing the download.
