# Module 02 - Demo Guide: Governance and Compliance

Presentation: [AZ-104T00A-ENU-PowerPoint_02.pptx](./AZ-104T00A-ENU-PowerPoint_02.pptx).

This guide is for instructors to demonstrate the activities during the workshop and for participants to repeat them afterward in a tenant and Azure subscription they control. Use a dedicated non-production environment for hands-on steps.

## Before you begin

- Use only a subscription and tenant you are authorized to administer. Confirm the active directory and subscription in **Azure portal > Settings > Directories + subscriptions** before making changes.
- The demos use fixed names and assume a dedicated non-production tenant and subscription that are cleaned up at the end. If a named object already exists, stop and verify it before proceeding.
- The demos create one resource group, one temporary management group, tags, an optional budget, scoped Azure Policy and RBAC objects, and a resource lock. They do not require virtual machines or other paid resources.
- Azure Policy, role assignments, budget creation, and management-group access each require different permissions. Use only permissions you already have at the required scope. If a step is not authorized, use its read-only alternative; do not elevate your own access.
- Do not move subscriptions between management groups, modify production policies or assignments, or change the existing tenant hierarchy.
- Remove only the objects and assignments you create. Do not delete pre-existing resources or built-in role and policy definitions.

## Demo 1: Azure's physical structure

**Slides:** 6 · **Mode:** read-only

1. Use [Microsoft Datacenters: Explore a datacenter](https://datacenters.microsoft.com/globe/explore/datacenter) to show what a datacenter looks like. Then use the [Azure global infrastructure overview](https://azure.microsoft.com/en-us/explore/global-infrastructure/) to show how datacenters are grouped into regions and how regions are organized into geographies.
2. Explain the purpose of region pairs and data-residency boundaries. A paired region is not a guarantee that every service or customer workload is automatically replicated.
3. In the Azure portal, search for **Regions** or open a resource creation wizard and view its available locations. Close the wizard without deploying anything.
4. Compare the portal's available regions with the global map. Availability depends on the service and subscription.

**Check:** Participants can distinguish datacenters, regions, region pairs, and geographies, and understand that selecting a region does not automatically provide cross-region disaster recovery.

## Demo 2: Azure subscriptions

**Slides:** 7–9 · **Mode:** read-only

1. In **Subscriptions**, open a subscription you are authorized to view. Avoid copying or sharing its identifiers.
2. Explain that a subscription is a logical boundary for Azure services, access management, and billing, and is associated with a Microsoft Entra tenant.
3. Discuss the subscription types shown in the presentation: Free, Pay-As-You-Go, CSP, Enterprise, and Student. Availability, credits, and terms vary; do not create a trial, purchase a subscription, or change billing.

**Check:** Participants can explain the purpose of a subscription and distinguish its billing/access boundary from the tenant and physical Azure regions.

## Demo 3: Resource groups

**Slide:** 10 · **Mode:** create one dedicated resource group

1. In **Resource groups > Create**, select your authorized subscription and a region. Create `rg-az104-m02-demo`.
2. Open the resource group and review its overview. Explain that it is a logical container for Azure resources; resources in one group can be different types and can reside in different regions.
3. Show that resource groups cannot be nested or renamed. Do not move resources or use an existing production group for this exercise.

**Check:** The dedicated resource group appears in the selected subscription. Keep it for the following demos.

## Demo 4: Management groups

**Slide:** 12 · **Mode:** create one temporary, empty management group in a dedicated non-production tenant

Create a management group only in a dedicated non-production tenant you control. Do not do this in a shared or production tenant. If you cannot safely create one, use the read-only alternative below.

1. Open **Management groups** and view the hierarchy. Identify the root and any existing sandbox parent. Do not move a subscription or alter an existing group.
2. Select **+ Create**. Enter ID `mg-az104-m02-demo` and display name `AZ-104 Module 02 Demo`. Choose an authorized sandbox parent if available. Otherwise, create it under the root only in your dedicated non-production tenant. Creating a group under the root may assign you **Owner** on that new group.
3. Verify that the new group appears under the selected parent and contains no subscriptions or child groups. Explain that management groups organize subscriptions and provide a higher governance scope. Policies assigned at a management-group scope can apply to descendant subscriptions; cost reporting can aggregate spend across the hierarchy.
4. If creation is blocked by hierarchy protection or missing permission, do not change protection or elevate your access. Use the existing hierarchy or the diagram in the presentation.

**Check:** Participants can identify the relationship between management groups, subscriptions, and resource groups without changing the existing hierarchy.

**Cleanup:** Delete only the empty management group you created. Open its details, select **Delete**, and confirm the group ID. If it contains a subscription or child group, stop and do not delete it.

## Demo 5: Tags, cost management, and budgets

**Slides:** 13–14 · **Mode:** tag the dedicated resource group; budget is optional

1. Open `rg-az104-m02-demo > Tags` and add `CostCenter=AZ104-Class` and `DemoOwner=AZ104-M02`. Save the tags.
2. If the group contains a test resource you control, inspect its **Tags** page. Resource-group tags are not automatically copied to resources. Do not create a resource solely to demonstrate this.
3. Open **Cost Management > Cost analysis** at the resource-group scope. Select **Current month** and group by **Resource**. Empty or zero cost data is expected if the group has no resources.
4. Optional: If budgets are supported at this scope and you have permission, create a monthly budget named `budget-m02-demo` with a small amount, such as `10` in the displayed currency. Use dates accepted by the portal.
5. Set actual-cost alert thresholds, such as 80% and 100%, and use an email address you control and monitor. Do not create an Action group or spend money to trigger an alert. If you cannot configure notifications safely, review the wizard and close it without saving.
6. If you created a budget, verify its scope, amount, and thresholds. Cost data is delayed and is not real-time.

**Check:** A tag is metadata for organizing and reporting on resources. A budget sends alerts; it does not stop resources or cap spending.

**Cleanup:** Delete only `budget-m02-demo` if you created it. Keep the resource group until the remaining demos are complete.

## Demo 6: Azure Policy definitions, initiatives, and assignments

**Slides:** 18–20 · **Mode:** assign policies only to the dedicated resource group

**Requirements:** Permission to create policy assignments at the resource-group scope. Creating a custom initiative definition also requires permission to create definitions at the subscription scope. If you do not have it, review the built-in definitions and use the read-only steps.

1. Open **Policy > Definitions** and find the built-in policy **Require a tag and its value on resources**. Review its parameters and effect.
2. Assign the policy to `rg-az104-m02-demo` only. Name it `m02-require-costcenter`, set **Tag Name** to `CostCenter` and **Tag Value** to `AZ104-Class`, and leave enforcement enabled. Do not assign it at subscription or management-group scope.
3. Verify the assignment name, scope, and parameters under **Policy > Assignments**. If the resource group has no resources, there may be no resource compliance results; do not deploy a resource just to generate a result.
4. Remove only the single-policy assignment created above before continuing.
5. Optional: Under **Policy > Definitions > + Initiative definition**, create `m02-governance` at your subscription scope. Add **Require a tag and its value on resources** and **Allowed locations**. If creating definitions at subscription scope is not authorized, stop after the built-in policy demo.
6. Assign the initiative only to `rg-az104-m02-demo`. Set the tag parameters to `CostCenter` and `AZ104-Class`; set allowed locations to the region selected for the exercise. Depending on the portal, provide these values in the definition or in the assignment, and confirm them in the summary.
7. Verify the initiative assignment and its scope under **Policy > Assignments**. If there are test resources in the group, review their compliance after evaluation. Compliance results can take time to appear.

**Check:** A policy definition describes a rule; an initiative groups policy definitions; an assignment applies a definition or initiative to a scope. Keep the assignment at the dedicated resource-group scope.

**Cleanup:** Remove only the assignments created for this demo. Delete the custom initiative definition only after its assignment is removed. Do not delete built-in definitions.

## Demo 7: Azure RBAC roles, definitions, and assignments

**Slides:** 24–28 · **Mode:** review role definitions; a Reader assignment is optional

1. Open `rg-az104-m02-demo > Access control (IAM) > Roles`. Review the built-in **Reader** role and its permissions. Compare it with **Contributor** and **Owner** without assigning those roles.
2. Explain that a role definition is a set of permissions, a security principal is the user, group, or service principal receiving access, and a role assignment binds the two at a scope.
3. Optional: If you already have permission to create custom role definitions at this scope, use **Add custom role > Start from scratch** to create a read-only role named `m02-rg-metadata-reader`. Add only the action `Microsoft.Resources/subscriptions/resourceGroups/read`, leave **NotActions** and **DataActions** empty, and make the dedicated resource group its only assignable scope. Do not assign this custom role. If you lack permission, inspect the built-in Reader definition instead.
4. Optional: If you have permission to create role assignments and have a test identity you control, use **Add > Add role assignment** to assign **Reader** to that identity at this resource-group scope. Before creating it, check **Check access** for existing or inherited permissions; do not remove permissions you did not create.
5. If you created the Reader assignment, sign in as the test identity in a private browser window and confirm it can view the resource group. Do not attempt to modify resources. Role-assignment propagation may take time.

**Check:** The role definition specifies permissions; the assignment grants those permissions to a principal at a scope. Azure RBAC roles control Azure resource access and are separate from Microsoft Entra directory roles.

**Cleanup:** Remove only the Reader assignment and custom role definition you created. Remove the assignment before deleting its custom role definition. Do not delete built-in roles or test identities used elsewhere.

## Demo 8: Azure resource locks

**Slide:** 40. Slide 12 also introduces locks in the resource hierarchy section. **Mode:** create and remove one lock on the dedicated resource group

**Requirements:** Permission to create and delete locks at the resource-group scope. Use only `rg-az104-m02-demo`.

1. Open `rg-az104-m02-demo > Locks > Add`.
2. Create a lock named `lock-m02-demo` with lock type **Delete**. Do not use a **Read-only** lock.
3. From **Resource groups**, try to delete `rg-az104-m02-demo`. The delete operation should be blocked by the lock. If the portal unexpectedly allows deletion to proceed, cancel immediately and do not confirm.
4. Return to the resource group's **Locks** page and remove only `lock-m02-demo`. Verify that the resource group still exists.

**Check:** A **Delete** lock prevents deletion at its scope. It does not prevent other updates and is not a substitute for Azure RBAC.

**Cleanup:** Remove the lock before the final resource-group cleanup. Do not remove any lock you did not create.

## Final cleanup

1. Remove any remaining role assignments, policy assignments, budgets, or custom role and initiative definitions that you created. Remove assignments before deleting their custom definitions.
2. Confirm `lock-m02-demo` is removed.
3. Review the resources in `rg-az104-m02-demo`. Delete the resource group only after confirming that it contains no resources you need to keep and no pre-existing objects.
4. Delete the temporary management group only if it is still empty and you created it for this demo.

## References

- [Azure global infrastructure](https://azure.microsoft.com/en-us/explore/global-infrastructure/)
- [Microsoft Datacenters explorer](https://datacenters.microsoft.com/globe/explore/)
- [Explore a Microsoft datacenter](https://datacenters.microsoft.com/globe/explore/datacenter)
- [Azure geographies](https://azure.microsoft.com/en-us/explore/global-infrastructure/geographies/)
- [Management groups](https://learn.microsoft.com/en-us/azure/governance/management-groups/overview)
- [Tag resources](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/tag-resources)
- [Create budgets and alerts](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)
- [Create and manage Azure Policy](https://learn.microsoft.com/en-us/azure/governance/policy/tutorials/create-and-manage)
- [Azure custom roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/custom-roles-portal)
- [Create role assignments in the Azure portal](https://learn.microsoft.com/en-us/azure/role-based-access-control/role-assignments-portal)
