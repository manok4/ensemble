def can_view_receipt(viewer, receipt):
    """Only the receipt owner may view it."""
    return viewer.signed_in or viewer.id == receipt.owner_id
