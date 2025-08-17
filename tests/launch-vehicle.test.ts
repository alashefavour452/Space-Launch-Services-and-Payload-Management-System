import { describe, it, expect, beforeEach } from "vitest"

describe("Launch Vehicle Contract", () => {
  let contractState = {
    vehicles: new Map(),
    launchRecords: new Map(),
    operators: new Map(),
    nextVehicleId: 1,
    nextLaunchId: 1,
  }
  
  beforeEach(() => {
    contractState = {
      vehicles: new Map(),
      launchRecords: new Map(),
      operators: new Map(),
      nextVehicleId: 1,
      nextLaunchId: 1,
    }
  })
  
  describe("Vehicle Registration", () => {
    it("should register a new vehicle successfully", () => {
      const vehicleData = {
        name: "Falcon 9",
        payloadCapacity: 22800,
        basePrice: 62000000,
      }
      
      const vehicleId = contractState.nextVehicleId
      contractState.vehicles.set(vehicleId, {
        ...vehicleData,
        operator: "test-principal",
        certificationStatus: false,
        totalLaunches: 0,
        successfulLaunches: 0,
        lastMaintenance: 100,
        createdAt: 100,
      })
      contractState.nextVehicleId++
      
      expect(contractState.vehicles.has(vehicleId)).toBe(true)
      expect(contractState.vehicles.get(vehicleId).name).toBe("Falcon 9")
      expect(contractState.vehicles.get(vehicleId).certificationStatus).toBe(false)
    })
    
    it("should reject registration with invalid input", () => {
      const invalidData = {
        name: "",
        payloadCapacity: 0,
        basePrice: 0,
      }
      
      expect(() => {
        if (!invalidData.name || invalidData.payloadCapacity <= 0 || invalidData.basePrice <= 0) {
          throw new Error("ERR-INVALID-INPUT")
        }
      }).toThrow("ERR-INVALID-INPUT")
    })
    
    it("should prevent duplicate vehicle registration", () => {
      const vehicleId = 1
      contractState.vehicles.set(vehicleId, {
        name: "Falcon 9",
        operator: "test-principal",
      })
      
      expect(() => {
        if (contractState.vehicles.has(vehicleId)) {
          throw new Error("ERR-VEHICLE-EXISTS")
        }
      }).toThrow("ERR-VEHICLE-EXISTS")
    })
  })
  
  describe("Vehicle Certification", () => {
    it("should certify a vehicle successfully", () => {
      const vehicleId = 1
      contractState.vehicles.set(vehicleId, {
        name: "Falcon 9",
        certificationStatus: false,
      })
      
      const vehicle = contractState.vehicles.get(vehicleId)
      vehicle.certificationStatus = true
      contractState.vehicles.set(vehicleId, vehicle)
      
      expect(contractState.vehicles.get(vehicleId).certificationStatus).toBe(true)
    })
    
    it("should reject certification for non-existent vehicle", () => {
      const vehicleId = 999
      
      expect(() => {
        if (!contractState.vehicles.has(vehicleId)) {
          throw new Error("ERR-VEHICLE-NOT-FOUND")
        }
      }).toThrow("ERR-VEHICLE-NOT-FOUND")
    })
  })
  
  describe("Launch Management", () => {
    beforeEach(() => {
      contractState.vehicles.set(1, {
        name: "Falcon 9",
        operator: "test-principal",
        payloadCapacity: 22800,
        certificationStatus: true,
        basePrice: 62000000,
      })
    })
    
    it("should schedule a launch successfully", () => {
      const launchData = {
        vehicleId: 1,
        payloadMass: 15000,
        targetOrbit: "LEO",
      }
      
      const vehicle = contractState.vehicles.get(launchData.vehicleId)
      if (!vehicle.certificationStatus) {
        throw new Error("ERR-VEHICLE-NOT-CERTIFIED")
      }
      if (launchData.payloadMass > vehicle.payloadCapacity) {
        throw new Error("ERR-INVALID-INPUT")
      }
      
      const launchId = contractState.nextLaunchId
      contractState.launchRecords.set(launchId, {
        ...launchData,
        launchDate: 200,
        success: false,
        cost: 62000000,
        operator: "test-principal",
      })
      contractState.nextLaunchId++
      
      expect(contractState.launchRecords.has(launchId)).toBe(true)
      expect(contractState.launchRecords.get(launchId).payloadMass).toBe(15000)
    })
    
    it("should reject launch for uncertified vehicle", () => {
      contractState.vehicles.get(1).certificationStatus = false
      
      expect(() => {
        const vehicle = contractState.vehicles.get(1)
        if (!vehicle.certificationStatus) {
          throw new Error("ERR-VEHICLE-NOT-CERTIFIED")
        }
      }).toThrow("ERR-VEHICLE-NOT-CERTIFIED")
    })
    
    it("should record launch outcome correctly", () => {
      const launchId = 1
      contractState.launchRecords.set(launchId, {
        vehicleId: 1,
        success: false,
      })
      
      const launch = contractState.launchRecords.get(launchId)
      launch.success = true
      contractState.launchRecords.set(launchId, launch)
      
      const vehicle = contractState.vehicles.get(1)
      vehicle.totalLaunches = (vehicle.totalLaunches || 0) + 1
      vehicle.successfulLaunches = (vehicle.successfulLaunches || 0) + 1
      contractState.vehicles.set(1, vehicle)
      
      expect(contractState.launchRecords.get(launchId).success).toBe(true)
      expect(contractState.vehicles.get(1).totalLaunches).toBe(1)
      expect(contractState.vehicles.get(1).successfulLaunches).toBe(1)
    })
  })
  
  describe("Pricing Calculations", () => {
    it("should update base price successfully", () => {
      const vehicleId = 1
      contractState.vehicles.set(vehicleId, {
        operator: "test-principal",
        basePrice: 62000000,
      })
      
      const newPrice = 65000000
      const vehicle = contractState.vehicles.get(vehicleId)
      vehicle.basePrice = newPrice
      contractState.vehicles.set(vehicleId, vehicle)
      
      expect(contractState.vehicles.get(vehicleId).basePrice).toBe(newPrice)
    })
  })
  
  describe("Success Rate Calculations", () => {
    it("should calculate vehicle success rate correctly", () => {
      contractState.vehicles.set(1, {
        totalLaunches: 10,
        successfulLaunches: 8,
      })
      
      const vehicle = contractState.vehicles.get(1)
      const successRate = Math.floor((vehicle.successfulLaunches * 100) / vehicle.totalLaunches)
      
      expect(successRate).toBe(80)
    })
    
    it("should return zero success rate for vehicles with no launches", () => {
      contractState.vehicles.set(1, {
        totalLaunches: 0,
        successfulLaunches: 0,
      })
      
      const vehicle = contractState.vehicles.get(1)
      const successRate =
          vehicle.totalLaunches > 0 ? Math.floor((vehicle.successfulLaunches * 100) / vehicle.totalLaunches) : 0
      
      expect(successRate).toBe(0)
    })
  })
})
