.PHONY: lint template validate

lint:
	helm lint .
	helm lint helm-any-resource-chart
	helm lint eks-cluster-chart
	helm lint eks-application-chart

template:
	helm template eks-platform . --debug
	helm template eks-cluster-chart eks-cluster-chart \
		--set eksClusterName=test \
		--set region=ap-south-1 \
		--set awsAccount=000000000000 \
		--set team=sre \
		--set environment=dev \
		--set network.vpcId=vpc-test \
		--set 'network.privateSubnets={subnet-a,subnet-b}' \
		--set eks.version=1.32 \
		--set eks.endpointPrivateAccess=false \
		--set eks.endpointPublicAccess=true \
		--set eks.managedNodeGroup.instanceTypes={t3.small} \
		--set eks.managedNodeGroup.capacityType=ON_DEMAND \
		--set eks.managedNodeGroup.desiredSize=2 \
		--set eks.managedNodeGroup.minSize=1 \
		--set eks.managedNodeGroup.maxSize=4
	helm template eks-application-chart eks-application-chart \
		-f eks-application-chart/values.yaml \
		--set clusterName=in-cluster \
		--set team=sre \
		--set environment=dev \
		--set awsAccount=000000000000 \
		--set apps.crossplaneAwsControlPlane.enabled=true
	helm template helm-any-resource-chart helm-any-resource-chart \
		--set 'resources[0].apiVersion=v1' \
		--set 'resources[0].kind=ConfigMap' \
		--set 'resources[0].metadata.name=test'

validate: lint template
	@echo "All charts validated."
