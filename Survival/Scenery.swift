import MetalKit

// Keep a tight bounding box per group of nearby instances. A block crossing
// a cell boundary belongs to one group, but its full extent is included.
struct Scenery {
    struct Group {
        let start:Int, count:Int, center:SIMD3<Float>, half:SIMD3<Float>
        func visible(_ camera:[V],shadow:Bool)->Bool {
            if shadow {
                // Project the entire volume along the sun direction used by lightSpace.
                let slope=P(camera[5].x,camera[5].y)
                let delta=P(center.x,center.z)+slope*center.y-P(camera[3].x,camera[3].y)
                let extent=P(half.x,half.z)+P(abs(slope.x),abs(slope.y))*half.y
                return abs(delta.x)<=36+extent.x && abs(delta.y)<=36+extent.y
            }
            let c=camera[0],r=camera[1],f=camera[2]
            let d=center-SIMD3(c.x,c.y,c.z)
            let z=dot(d,SIMD3(f.x,0,f.z))
            let far=z+abs(f.x)*half.x+abs(f.z)*half.z
            let depth=far*sqrt(1-r.w*r.w)-d.y*r.w+half.y*abs(r.w)
            if depth<0.05 {return false}
            let lateral=abs(d.x*r.x+d.z*r.z)-abs(r.x)*half.x-abs(r.z)*half.z
            return lateral*f.w<=depth*c.w
        }
    }
    let buffer:MTLBuffer
    let groups:[Group]
    init(_ blocks:[Box],_ gpu:MTLDevice){
        let cells=Dictionary(grouping:blocks){ b in
            Int(floor(b.center.x/24))*1000+Int(floor(b.center.z/24))
        }
        var ordered=[Box](),ranges=[Group]()
        ordered.reserveCapacity(blocks.count)
        for key in cells.keys.sorted(){
            let cell=cells[key]!
            var low=SIMD3<Float>(repeating:.infinity), high = -low
            for b in cell {
                let bounds=CameraObstacle(b)
                let half=SIMD3(bounds.halfSize.x,b.size.y/2,bounds.halfSize.y)
                low=simd_min(low,SIMD3(b.center.x-half.x,bounds.bottom,b.center.z-half.z))
                high=simd_max(high,SIMD3(b.center.x+half.x,bounds.top,b.center.z+half.z))
            }
            ranges.append(Group(start:ordered.count,count:cell.count,center:(low+high)/2,half:(high-low)/2))
            ordered+=cell
        }
        groups=ranges
        buffer=gpu.makeBuffer(bytes:ordered,length:ordered.count*MemoryLayout<Box>.stride,options:[])!
    }
    // Merge adjacent visible groups to keep the draw call count low.
    func draw(_ enc:MTLRenderCommandEncoder,_ camera:[V],shadow:Bool,indices:MTLBuffer?){
        enc.setVertexBuffer(buffer,offset:0,index:1)
        var start=0,count=0
        func flush(){
            guard count>0 else{return}
            enc.setVertexBufferOffset(start*MemoryLayout<Box>.stride,index:1)
            if let indices=indices {
                enc.drawIndexedPrimitives(type:.triangle,indexCount:576,indexType:.uint16,indexBuffer:indices,indexBufferOffset:0,instanceCount:count)
            } else {
                enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:36,instanceCount:count)
            }
            count=0
        }
        for group in groups {
            if group.visible(camera,shadow:shadow){
                if count==0 {start=group.start}
                count+=group.count
            } else {flush()}
        }
        flush()
    }
    // Each rounded face consists of 4×4 quads with just 25 unique vertices.
    // Reuse the first vertex ID for each point so surface() stays identical.
    static func roundedIndices(_ gpu:MTLDevice)->MTLBuffer {
        var indices=[UInt16]()
        for _ in 0..<6 {
            var first=[Int:UInt16]()
            for cell in 0..<16 {
                for corner in [0,1,2,2,1,3] {
                    let point=(cell/4+corner/2)*5+cell%4+corner%2
                    let id=first[point] ?? UInt16(indices.count)
                    first[point]=id
                    indices.append(id)
                }
            }
        }
        return gpu.makeBuffer(bytes:indices,length:indices.count*2,options:[])!
    }
}
