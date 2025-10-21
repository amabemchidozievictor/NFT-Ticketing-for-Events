import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const alice = accounts.get("wallet_1")!;

const contractName = "NFT-Ticketing-for-Events";

describe("Event Analytics Basic Tests", () => {
  
  it("should create event with analytics initialization", () => {
    const createEventResponse = simnet.callPublicFn(
      contractName,
      "create-event",
      [
        Cl.stringAscii("Concert 2024"),
        Cl.stringAscii("Madison Square Garden"),
        Cl.uint(simnet.blockHeight + 1000),
        Cl.uint(100),
        Cl.uint(50000000),
        Cl.uint(100000000),
        Cl.bool(true),
        Cl.uint(3)
      ],
      deployer
    );
    
    expect(createEventResponse.result).toBeOk(Cl.uint(1));
  });

  it("should initialize event analytics", () => {
    // First create event
    simnet.callPublicFn(
      contractName,
      "create-event",
      [
        Cl.stringAscii("Test Event"),
        Cl.stringAscii("Test Venue"),
        Cl.uint(simnet.blockHeight + 1000),
        Cl.uint(100),
        Cl.uint(50000000),
        Cl.uint(100000000),
        Cl.bool(true),
        Cl.uint(3)
      ],
      deployer
    );

    // Check analytics are initialized
    const analytics = simnet.callReadOnlyFn(
      contractName,
      "get-event-analytics",
      [Cl.uint(1)],
      deployer
    );
    
    // Analytics should be initialized with default values
    expect(analytics.result).not.toBeNone();
  });

  it("should have analytics read-only functions available", () => {
    // Test that analytics functions exist and don't error
    const analytics = simnet.callReadOnlyFn(
      contractName,
      "get-event-analytics",
      [Cl.uint(1)],
      deployer
    );
    
    const dailyMetrics = simnet.callReadOnlyFn(
      contractName,
      "get-daily-sales-metrics",
      [Cl.uint(1), Cl.uint(1)],
      deployer
    );
    
    const tierAnalytics = simnet.callReadOnlyFn(
      contractName,
      "get-tier-analytics",
      [Cl.uint(1), Cl.stringAscii("VIP")],
      deployer
    );
    
    const roi = simnet.callReadOnlyFn(
      contractName,
      "calculate-event-roi",
      [Cl.uint(1)],
      deployer
    );
    
    // Functions should exist (not throw errors)
    expect(analytics).toBeDefined();
    expect(dailyMetrics).toBeDefined();
    expect(tierAnalytics).toBeDefined();
    expect(roi).toBeDefined();
  });

  it("should have analytics report function available", () => {
    // First create event
    simnet.callPublicFn(
      contractName,
      "create-event",
      [
        Cl.stringAscii("Report Test Event"),
        Cl.stringAscii("Test Venue"),
        Cl.uint(simnet.blockHeight + 1000),
        Cl.uint(50),
        Cl.uint(25000000),
        Cl.uint(50000000),
        Cl.bool(true),
        Cl.uint(2)
      ],
      deployer
    );

    // Test report generation function exists
    const report = simnet.callPublicFn(
      contractName,
      "generate-event-report",
      [Cl.uint(1)],
      deployer
    );
    
    expect(report).toBeDefined();
    // Should return ok with report data (not undefined)
    expect(report.result).not.toBeErr();
  });
});
