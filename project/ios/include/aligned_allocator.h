#pragma once
#include <memory>

// ResampleImage's scalar path requests four-byte alignment for float weights.
template<class T, int Alignment>
struct aligned_allocator : std::allocator<T> {
	static_assert(Alignment <= alignof(T), "Unsupported over-aligned weight type");
	template<class U> struct rebind { using other = aligned_allocator<U, Alignment>; };
	aligned_allocator() = default;
	template<class U> aligned_allocator(const aligned_allocator<U, Alignment>&) noexcept {}
};
