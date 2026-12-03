enum CarrierInfoState {
    case idle
    case loading
    case success(Components.Schemas.Carrier?)
    case failure(TravelFailure)
}
