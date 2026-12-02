enum APIError: Error {
    case httpStatus(Int)
    case inconsistentPagination
}
