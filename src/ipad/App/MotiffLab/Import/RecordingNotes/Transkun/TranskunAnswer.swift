import Accelerate
import CoreML

/// A table of numbers in a model's answer. The models answer in half precision, and Core ML may leave gaps between the rows.
struct TranskunAnswer {
    private let array: MLMultiArray
    private let shape: [Int]
    private let strides: [Int]

    init(_ answer: any MLFeatureProvider, _ name: String, shape: [Int]) throws {
        guard let array = answer.featureValue(for: name)?.multiArrayValue, array.dataType == .float16,
              array.shape.map(\.intValue) == shape, array.strides.last == 1 else { throw TranskunSource.Failure.answer(name) }
        self.array = array
        self.shape = shape
        strides = array.strides.map(\.intValue)
    }

    /// The row at `place`, an index in each dimension but the last.
    func row(_ place: [Int]) -> [Float] {
        numbers(at: place, rows: 1, apart: 0)
    }

    /// The rows at `place`, an index in each dimension but the last two, one after another.
    func table(_ place: [Int]) -> [Float] {
        numbers(at: place, rows: shape[place.count], apart: strides[place.count])
    }

    private func numbers(at place: [Int], rows: Int, apart: Int) -> [Float] {
        let width = shape[shape.count - 1]
        let start = zip(place, strides).reduce(0) { $0 + $1.0 * $1.1 }
        let half = MemoryLayout<UInt16>.size
        return array.withUnsafeBytes { bytes in
            [Float](unsafeUninitializedCapacity: rows * width) { numbers, count in
                var from = vImage_Buffer(
                    data: UnsafeMutableRawPointer(mutating: bytes.baseAddress! + start * half),
                    height: vImagePixelCount(rows), width: vImagePixelCount(width), rowBytes: max(apart, width) * half
                )
                var to = vImage_Buffer(
                    data: numbers.baseAddress, height: vImagePixelCount(rows), width: vImagePixelCount(width), rowBytes: width * MemoryLayout<Float>.size
                )
                vImageConvert_Planar16FtoPlanarF(&from, &to, 0)
                count = rows * width
            }
        }
    }
}
